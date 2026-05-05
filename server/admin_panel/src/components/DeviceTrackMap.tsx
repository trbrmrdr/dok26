import { useEffect, useMemo, useRef, useState } from "react";
import type { ReactNode } from "react";
import { Box, Typography } from "@mui/material";
import maplibregl from "maplibre-gl";
import "maplibre-gl/dist/maplibre-gl.css";

type AdminRecord = Record<string, any>;

interface ChartPoint {
  id?: string;
  timestamp: string;
  [key: string]: string | number | null | undefined;
}

type GeoGeometry =
  | { type: "LineString"; coordinates: number[][] }
  | { type: "Point"; coordinates: number[] }
  | null;

interface GeoFeature {
  id?: string;
  geometry: GeoGeometry;
  properties?: AdminRecord;
}

export interface GeoJsonResponse {
  type: "FeatureCollection";
  device_id: string;
  features: GeoFeature[];
  fallbackCoordinates: number[][];
}

interface TrackPoint {
  id: string;
  coordinates: number[];
  timestamp: string | null;
  gapSec: number;
  accuracyM: number | null;
  heartRate: number | null;
  spo2: number | null;
  steps: number | null;
  battery: number | null;
  properties: AdminRecord;
}

const MAP_STYLE_URL =
  import.meta.env.VITE_MAP_STYLE_URL || "https://tiles.openfreemap.org/styles/liberty";

const emptyFeatureCollection = {
  type: "FeatureCollection" as const,
  features: []
};

const toNumber = (value: unknown): number | null => {
  if (value == null || value === "") {
    return null;
  }
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
};

const isPointGeometry = (geometry: GeoGeometry): geometry is { type: "Point"; coordinates: number[] } => {
  return (
    Boolean(geometry) &&
    geometry?.type === "Point" &&
    Array.isArray(geometry.coordinates) &&
    geometry.coordinates.length >= 2 &&
    Number.isFinite(Number(geometry.coordinates[0])) &&
    Number.isFinite(Number(geometry.coordinates[1]))
  );
};

const closestHealthPoint = (
  timestamp: string | null,
  healthPoints: ChartPoint[],
  windowMinutes: number
): ChartPoint | null => {
  if (!timestamp) {
    return null;
  }
  const targetMs = Date.parse(timestamp);
  if (!Number.isFinite(targetMs)) {
    return null;
  }

  const windowMs = windowMinutes * 60 * 1000;
  let closest: ChartPoint | null = null;
  let closestDistance = Number.POSITIVE_INFINITY;

  for (const point of healthPoints) {
    const pointMs = Date.parse(point.timestamp);
    if (!Number.isFinite(pointMs)) {
      continue;
    }
    const distance = Math.abs(pointMs - targetMs);
    if (distance <= windowMs && distance < closestDistance) {
      closest = point;
      closestDistance = distance;
    }
  }

  return closest;
};

const closestTrackPoint = (
  timestamp: string,
  points: TrackPoint[]
): { point: TrackPoint; deltaMinutes: number } | null => {
  const targetMs = Date.parse(timestamp);
  if (!Number.isFinite(targetMs) || !points.length) {
    return null;
  }

  let closest: TrackPoint | null = null;
  let closestDistance = Number.POSITIVE_INFINITY;

  for (const point of points) {
    const pointMs = point.timestamp ? Date.parse(point.timestamp) : Number.NaN;
    if (!Number.isFinite(pointMs)) {
      continue;
    }
    const distance = Math.abs(pointMs - targetMs);
    if (distance < closestDistance) {
      closest = point;
      closestDistance = distance;
    }
  }

  return closest
    ? {
        point: closest,
        deltaMinutes: Math.round(closestDistance / 60000)
      }
    : null;
};

const formatDateTime = (value: unknown): string => {
  if (!value) {
    return "-";
  }
  const parsed = new Date(String(value));
  if (Number.isNaN(parsed.getTime())) {
    return String(value);
  }
  return parsed.toLocaleString();
};

const getTrackPoints = (
  geojson: GeoJsonResponse | null,
  healthPoints: ChartPoint[],
  hrWindowMinutes: number
): TrackPoint[] => {
  const pointFeatures =
    geojson?.features.filter((feature) => feature.properties?.kind === "point" && isPointGeometry(feature.geometry)) || [];

  const basePoints = pointFeatures.length
    ? pointFeatures.map((feature, index) => ({
        id: String(feature.id || `${feature.properties?.chunk_id || "point"}:${index}`),
        coordinates: (feature.geometry as { type: "Point"; coordinates: number[] }).coordinates,
        properties: feature.properties || {}
      }))
    : (geojson?.fallbackCoordinates || []).map((coordinates, index) => ({
        id: `fallback:${index}`,
        coordinates,
        properties: { point_index: index } as AdminRecord
      }));

  return basePoints
    .map((point) => {
      const timestamp = point.properties.timestamp || null;
      const health = closestHealthPoint(timestamp, healthPoints, hrWindowMinutes);
      return {
        id: point.id,
        coordinates: point.coordinates,
        timestamp,
        gapSec: Number(point.properties.gap_sec || 0),
        accuracyM: toNumber(point.properties.accuracy_m),
        heartRate: toNumber(health?.heart_rate),
        spo2: toNumber(health?.spo2),
        steps: toNumber(health?.steps),
        battery: toNumber(health?.battery),
        properties: point.properties
      };
    })
    .filter((point) => point.coordinates.length >= 2)
    .sort((a, b) => {
      const aTime = a.timestamp ? Date.parse(a.timestamp) : Number.NaN;
      const bTime = b.timestamp ? Date.parse(b.timestamp) : Number.NaN;
      if (Number.isFinite(aTime) && Number.isFinite(bTime) && aTime !== bTime) {
        return aTime - bTime;
      }
      const aChunkSort = Number(a.properties.chunk_sort || 0);
      const bChunkSort = Number(b.properties.chunk_sort || 0);
      if (aChunkSort !== bChunkSort) {
        return aChunkSort - bChunkSort;
      }
      const aIndex = Number(a.properties.point_index || 0);
      const bIndex = Number(b.properties.point_index || 0);
      return aIndex - bIndex;
    });
};

const buildMapCollections = (
  points: TrackPoint[],
  healthPoints: ChartPoint[],
  gapThresholdMinutes: number,
  hrWindowMinutes: number
) => {
  const gapThresholdSec = gapThresholdMinutes * 60;
  const normalSegments: any[] = [];
  const gapSegments: any[] = [];

  for (let index = 1; index < points.length; index += 1) {
    const current = points[index];
    const previous = points[index - 1];
    const isGap = current.gapSec > gapThresholdSec;
    const feature = {
      type: "Feature" as const,
      id: `${previous.id}:${current.id}`,
      geometry: {
        type: "LineString" as const,
        coordinates: [previous.coordinates, current.coordinates]
      },
      properties: {
        is_gap: isGap,
        gap_sec: current.gapSec,
        gap_minutes: Math.round(current.gapSec / 60)
      }
    };
    if (isGap) {
      gapSegments.push(feature);
    } else {
      normalSegments.push(feature);
    }
  }

  const pointFeatures = points.map((point) => {
    const isGap = point.gapSec > gapThresholdSec;
    const accuracyRadius = Math.max(8, Math.min(48, (point.accuracyM || 0) / 12));
    const pointRadius = Math.max(5, Math.min(18, 5 + point.gapSec / 240 + (point.accuracyM || 0) / 120));
    return {
      type: "Feature" as const,
      id: point.id,
      geometry: {
        type: "Point" as const,
        coordinates: point.coordinates
      },
      properties: {
        ...point.properties,
        is_gap: isGap,
        radius: pointRadius,
        accuracy_radius: accuracyRadius,
        heart_rate: point.heartRate,
        spo2: point.spo2,
        steps: point.steps,
        battery: point.battery,
        has_hr: point.heartRate != null,
        popup_html: [
          `<strong>${formatDateTime(point.timestamp)}</strong>`,
          `Accuracy: ${point.accuracyM == null ? "-" : `${point.accuracyM} m`}`,
          `Gap: ${Math.round(point.gapSec / 60)} min`,
          `HR: ${point.heartRate == null ? "-" : `${point.heartRate} bpm`}`,
          `SpO2: ${point.spo2 == null ? "-" : `${point.spo2}%`}`,
          `Steps: ${point.steps == null ? "-" : point.steps}`,
          `Battery: ${point.battery == null ? "-" : `${point.battery}%`}`,
          `GPS adapter: ${point.properties.source_adapter_id || "-"}`,
          `Linked device: ${point.properties.linked_device_id || point.properties.local_device_id || "-"}`,
          `Device: ${point.properties.source_device_label || point.properties.source_device_id || "-"}`,
          `App: ${point.properties.source_app_version || "-"}`
        ].join("<br />")
      }
    };
  });

  const healthFeatures = healthPoints
    .map((healthPoint, index) => {
      const match = closestTrackPoint(healthPoint.timestamp, points);
      if (!match) {
        return null;
      }

      const heartRate = toNumber(healthPoint.heart_rate);
      const spo2 = toNumber(healthPoint.spo2);
      const steps = toNumber(healthPoint.steps);
      const battery = toNumber(healthPoint.battery);
      const matched = match.deltaMinutes <= hrWindowMinutes;
      const label = heartRate != null
        ? `${heartRate} bpm`
        : spo2 != null
          ? `${spo2}%`
          : steps != null
            ? `${steps} st`
            : "health";

      return {
        type: "Feature" as const,
        id: `${healthPoint.id || "health"}:${index}`,
        geometry: {
          type: "Point" as const,
          coordinates: match.point.coordinates
        },
        properties: {
          label,
          matched,
          delta_minutes: match.deltaMinutes,
          health_time: healthPoint.timestamp,
          gps_time: match.point.timestamp,
          heart_rate: heartRate,
          spo2,
          steps,
          battery,
          source: healthPoint.source || null,
          source_adapter_id: healthPoint.source_adapter_id || null,
          source_device_id: healthPoint.source_device_id || null,
          source_app_version: healthPoint.source_app_version || null,
          source_package_name: healthPoint.source_package_name || null,
          source_device_label: healthPoint.source_device_label || null,
          radius: Math.max(8, Math.min(18, heartRate == null ? 9 : 7 + heartRate / 18)),
          popup_html: [
            `<strong>Health ${formatDateTime(healthPoint.timestamp)}</strong>`,
            `Nearest GPS: ${formatDateTime(match.point.timestamp)}`,
            `Delta: ${match.deltaMinutes} min`,
            `HR: ${heartRate == null ? "-" : `${heartRate} bpm`}`,
            `SpO2: ${spo2 == null ? "-" : `${spo2}%`}`,
            `Steps: ${steps == null ? "-" : steps}`,
            `Battery: ${battery == null ? "-" : `${battery}%`}`,
            `Source: ${healthPoint.source || "-"}`,
            `Adapter: ${healthPoint.source_adapter_id || "-"}`,
            `Device: ${healthPoint.source_device_label || healthPoint.source_device_id || "-"}`,
            `App: ${healthPoint.source_app_version || "-"}`
          ].join("<br />")
        }
      };
    })
    .filter(Boolean);

  return {
    normalSegments: { type: "FeatureCollection" as const, features: normalSegments },
    gapSegments: { type: "FeatureCollection" as const, features: gapSegments },
    pointFeatures: { type: "FeatureCollection" as const, features: pointFeatures },
    healthFeatures: { type: "FeatureCollection" as const, features: healthFeatures },
    matchedHealthCount: healthFeatures.filter((feature: any) => feature.properties.matched).length
  };
};

const setSourceData = (map: maplibregl.Map, sourceId: string, data: any) => {
  const source = map.getSource(sourceId) as maplibregl.GeoJSONSource | undefined;
  if (source) {
    source.setData(data);
    return;
  }
  map.addSource(sourceId, { type: "geojson", data });
};

const addLayers = (map: maplibregl.Map) => {
  if (!map.getLayer("gps-track-normal")) {
    map.addLayer({
      id: "gps-track-normal",
      type: "line",
      source: "gps-track-normal",
      paint: {
        "line-color": "#2563eb",
        "line-width": 4,
        "line-opacity": 0.9
      }
    });
  }

  if (!map.getLayer("gps-track-gap")) {
    map.addLayer({
      id: "gps-track-gap",
      type: "line",
      source: "gps-track-gap",
      paint: {
        "line-color": "#ea580c",
        "line-width": 4,
        "line-opacity": 0.9,
        "line-dasharray": [1.5, 1.2]
      }
    });
  }

  if (!map.getLayer("gps-accuracy")) {
    map.addLayer({
      id: "gps-accuracy",
      type: "circle",
      source: "gps-points",
      paint: {
        "circle-radius": ["coalesce", ["get", "accuracy_radius"], 8],
        "circle-color": "#0891b2",
        "circle-opacity": 0.14,
        "circle-stroke-color": "#0891b2",
        "circle-stroke-opacity": 0.22,
        "circle-stroke-width": 1
      }
    });
  }

  if (!map.getLayer("gps-points")) {
    map.addLayer({
      id: "gps-points",
      type: "circle",
      source: "gps-points",
      paint: {
        "circle-radius": ["coalesce", ["get", "radius"], 6],
        "circle-color": [
          "case",
          ["==", ["get", "is_gap"], true],
          "#ea580c",
          ["==", ["get", "has_hr"], true],
          "#dc2626",
          "#2563eb"
        ],
        "circle-opacity": 0.92,
        "circle-stroke-color": "#ffffff",
        "circle-stroke-width": 1.5
      }
    });
  }

  if (!map.getLayer("gps-hr-labels")) {
    map.addLayer({
      id: "gps-hr-labels",
      type: "symbol",
      source: "gps-points",
      filter: ["==", ["get", "has_hr"], true],
      layout: {
        "text-field": ["concat", ["to-string", ["get", "heart_rate"]], " bpm"],
        "text-size": 12,
        "text-offset": [0, 1.2],
        "text-anchor": "top",
        "text-allow-overlap": false
      },
      paint: {
        "text-color": "#991b1b",
        "text-halo-color": "#ffffff",
        "text-halo-width": 1.4
      }
    });
  }

  if (!map.getLayer("health-points")) {
    map.addLayer({
      id: "health-points",
      type: "circle",
      source: "health-points",
      paint: {
        "circle-radius": ["coalesce", ["get", "radius"], 9],
        "circle-color": [
          "case",
          ["==", ["get", "matched"], true],
          "#dc2626",
          "#7c3aed"
        ],
        "circle-opacity": 0.88,
        "circle-stroke-color": "#ffffff",
        "circle-stroke-width": 2,
        "circle-translate": [16, -16]
      }
    });
  }

  if (!map.getLayer("health-labels")) {
    map.addLayer({
      id: "health-labels",
      type: "symbol",
      source: "health-points",
      layout: {
        "text-field": ["get", "label"],
        "text-size": 12,
        "text-offset": [1.6, -1.7],
        "text-anchor": "left",
        "text-allow-overlap": true
      },
      paint: {
        "text-color": [
          "case",
          ["==", ["get", "matched"], true],
          "#991b1b",
          "#581c87"
        ],
        "text-halo-color": "#ffffff",
        "text-halo-width": 1.4
      }
    });
  }
};

const fitToPoints = (map: maplibregl.Map, points: TrackPoint[]) => {
  if (!points.length) {
    return;
  }

  if (points.length === 1) {
    map.setCenter(points[0].coordinates as [number, number]);
    map.setZoom(15);
    return;
  }

  const bounds = new maplibregl.LngLatBounds();
  points.forEach((point) => bounds.extend(point.coordinates as [number, number]));
  map.fitBounds(bounds, { padding: 52, maxZoom: 16, duration: 350 });
};

export const DeviceTrackMap = ({
  fallback,
  gapThresholdMinutes,
  geojson,
  healthPoints,
  hrWindowMinutes
}: {
  fallback?: ReactNode;
  gapThresholdMinutes: number;
  geojson: GeoJsonResponse | null;
  healthPoints: ChartPoint[];
  hrWindowMinutes: number;
}) => {
  const containerRef = useRef<HTMLDivElement | null>(null);
  const mapRef = useRef<maplibregl.Map | null>(null);
  const [isReady, setIsReady] = useState(false);
  const [mapError, setMapError] = useState<string | null>(null);
  const points = useMemo(
    () => getTrackPoints(geojson, healthPoints, hrWindowMinutes),
    [geojson, healthPoints, hrWindowMinutes]
  );
  const collections = useMemo(
    () => buildMapCollections(points, healthPoints, gapThresholdMinutes, hrWindowMinutes),
    [gapThresholdMinutes, healthPoints, hrWindowMinutes, points]
  );

  useEffect(() => {
    if (!containerRef.current || mapRef.current) {
      return;
    }

    try {
      const map = new maplibregl.Map({
        attributionControl: { compact: false },
        center: points[0]?.coordinates as [number, number] | undefined,
        container: containerRef.current,
        style: MAP_STYLE_URL,
        zoom: points.length ? 13 : 2
      });
      map.addControl(new maplibregl.NavigationControl({ showCompass: true }), "top-right");
      map.on("load", () => setIsReady(true));
      map.on("error", (event) => {
        const message = event.error?.message || "Map failed to load";
        setMapError(message);
      });
      mapRef.current = map;
    } catch (error: any) {
      setMapError(error?.message || "Map failed to initialize");
    }

    return () => {
      mapRef.current?.remove();
      mapRef.current = null;
    };
    // initialize once
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    const map = mapRef.current;
    if (!map || !isReady) {
      return;
    }

    setSourceData(map, "gps-track-normal", collections.normalSegments);
    setSourceData(map, "gps-track-gap", collections.gapSegments);
    setSourceData(map, "gps-points", collections.pointFeatures);
    setSourceData(map, "health-points", collections.healthFeatures);
    addLayers(map);
    fitToPoints(map, points);
  }, [collections, isReady, points]);

  useEffect(() => {
    const map = mapRef.current;
    if (!map || !isReady || map.getLayer("gps-points") == null) {
      return;
    }

    const handleClick = (event: maplibregl.MapLayerMouseEvent) => {
      const feature = event.features?.[0];
      const html = String(feature?.properties?.popup_html || "");
      if (!html) {
        return;
      }
      new maplibregl.Popup()
        .setLngLat(event.lngLat)
        .setHTML(html)
        .addTo(map);
    };
    const handleEnter = () => {
      map.getCanvas().style.cursor = "pointer";
    };
    const handleLeave = () => {
      map.getCanvas().style.cursor = "";
    };

    map.on("click", "gps-points", handleClick);
    map.on("click", "health-points", handleClick);
    map.on("mouseenter", "gps-points", handleEnter);
    map.on("mouseenter", "health-points", handleEnter);
    map.on("mouseleave", "gps-points", handleLeave);
    map.on("mouseleave", "health-points", handleLeave);

    return () => {
      map.off("click", "gps-points", handleClick);
      map.off("click", "health-points", handleClick);
      map.off("mouseenter", "gps-points", handleEnter);
      map.off("mouseenter", "health-points", handleEnter);
      map.off("mouseleave", "gps-points", handleLeave);
      map.off("mouseleave", "health-points", handleLeave);
    };
  }, [isReady]);

  if (mapError) {
    return (
      <Box>
        <Typography sx={{ color: "text.secondary", fontSize: 13, mb: 1 }}>
          MapLibre/OpenFreeMap unavailable: {mapError}
        </Typography>
        {fallback}
      </Box>
    );
  }

  return (
    <Box>
      <Box
        ref={containerRef}
        sx={{
          border: "1px solid #cbd5e1",
          borderRadius: 1,
          height: { xs: 360, md: 520 },
          overflow: "hidden",
          width: "100%"
        }}
      />
      <Typography sx={{ color: "text.secondary", fontSize: 12, mt: 1 }}>
        {points.length} GPS points. Orange line/points mean a gap above {gapThresholdMinutes} min.
        Health badges: {collections.healthFeatures.features.length} shown, {collections.matchedHealthCount} within +/- {hrWindowMinutes} min.
      </Typography>
    </Box>
  );
};
