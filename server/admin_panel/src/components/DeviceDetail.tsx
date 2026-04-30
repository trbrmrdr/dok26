import { useEffect, useMemo, useState } from "react";
import type { ReactNode } from "react";
import {
  Box,
  Button,
  FormControl,
  FormControlLabel,
  InputLabel,
  MenuItem,
  Paper,
  Select,
  Slider,
  Stack,
  Switch,
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableRow,
  TextField,
  Typography
} from "@mui/material";
import { Loading, Title, useNotify, useRedirect } from "react-admin";
import { useParams } from "react-router-dom";
import { adminApiUrl, adminHttpClient } from "../utils/adminApi";
import { DeviceTrackMap } from "./DeviceTrackMap";
import { JsonBlock, formatJsonText } from "./JsonBlock";

type AdminRecord = Record<string, any>;

interface DeviceDetailResponse {
  id: string;
  device: AdminRecord;
  diagnostics: AdminRecord | null;
  mapLatest: AdminRecord | null;
  scope?: {
    mode: DeviceScopeMode;
    deviceIds: string[];
    devices: AdminRecord[];
  };
  counts: Record<string, number>;
  recent: {
    locationChunks: AdminRecord[];
    healthChunks: AdminRecord[];
    runtimeLogChunks: AdminRecord[];
    snapshots: AdminRecord[];
  };
}

interface ChartPoint {
  id?: string;
  timestamp: string;
  [key: string]: string | number | null | undefined;
}

interface ChartResponse {
  points: ChartPoint[];
}

type TimeRange = { startMs: number; endMs: number };

type DeviceScopeMode = "single" | "linked" | "owner";

type GeoGeometry =
  | { type: "LineString"; coordinates: number[][] }
  | { type: "Point"; coordinates: number[] }
  | null;

interface GeoFeature {
  type?: "Feature";
  id?: string;
  geometry: GeoGeometry;
  properties?: AdminRecord;
}

interface GeoJsonResponse {
  type: "FeatureCollection";
  device_id: string;
  scope?: {
    mode: DeviceScopeMode;
    deviceIds: string[];
  };
  features: GeoFeature[];
  fallbackCoordinates: number[][];
}

type ChartVisibilityKey =
  | "heartRate"
  | "spo2"
  | "steps"
  | "battery"
  | "gpsPoints"
  | "gpsAccuracy";

type ChartVisibilityState = Record<ChartVisibilityKey, boolean>;

interface CoordinateRow {
  id: string;
  timestamp: string | null;
  lat: number;
  lon: number;
  accuracyM: number | null;
  chunkId: string | null;
  provider: string | null;
  sourceAppVersion: string | null;
  sourceDeviceId: string | null;
  sourceDeviceLabel: string | null;
  sourcePackageName: string | null;
  healthDeltaMin: number | null;
  matchedHealth: boolean;
  heartRate: number | null;
  spo2: number | null;
  steps: number | null;
  battery: number | null;
}

interface PolicyFormState {
  revision: string;
  latestSyncSeconds: string;
  gpsIntervalSeconds: string;
  gpsAccuracyTargetM: string;
  gpsRetryPoorAccuracySeconds: string;
  gpsMinDistanceM: string;
  uploadIntervalSeconds: string;
  uploadMaxChunkSize: string;
  appUpdateCheckIntervalSeconds: string;
  appUpdateMetadataUrl: string;
  gps: boolean;
  healthConnect: boolean;
  ble: boolean;
  upload: boolean;
  appUpdate: boolean;
  appUpdateAutoDownload: boolean;
  appUpdateAutoInstall: boolean;
  noticeId: string;
  noticeTitle: string;
  noticeBody: string;
}

const useAdminFetch = <T,>(url: string | null) => {
  const notify = useNotify();
  const [data, setData] = useState<T | null>(null);
  const [isLoading, setIsLoading] = useState(Boolean(url));
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!url) {
      setData(null);
      setIsLoading(false);
      return;
    }

    let active = true;
    setIsLoading(true);
    setError(null);
    setData(null);

    adminHttpClient(url)
      .then(({ json }) => {
        if (active) {
          setData(json as T);
        }
      })
      .catch((loadError) => {
        if (!active) {
          return;
        }
        const message = loadError?.message || "Failed to load data";
        setError(message);
        notify(message, { type: "warning" });
      })
      .finally(() => {
        if (active) {
          setIsLoading(false);
        }
      });

    return () => {
      active = false;
    };
  }, [notify, url]);

  return { data, isLoading, error };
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

const formatShortDateTime = (value: unknown): string => {
  if (!value) {
    return "-";
  }
  const parsed = value instanceof Date
    ? value
    : new Date(typeof value === "number" ? value : String(value));
  if (Number.isNaN(parsed.getTime())) {
    return String(value);
  }
  return parsed.toLocaleString(undefined, {
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    month: "2-digit"
  });
};

const formatRange = (range: TimeRange | null): string => {
  if (!range) {
    return "all data";
  }
  return `${formatShortDateTime(range.startMs)} - ${formatShortDateTime(range.endMs)}`;
};

const toDateTimeInputValue = (value: unknown): string => {
  if (value == null || value === "") {
    return "";
  }
  const parsed = value instanceof Date
    ? value
    : new Date(typeof value === "number" ? value : String(value));
  if (Number.isNaN(parsed.getTime())) {
    return "";
  }
  const local = new Date(parsed.getTime() - parsed.getTimezoneOffset() * 60000);
  return local.toISOString().slice(0, 16);
};

const parseDateTimeInputMs = (value: string): number | null => {
  if (!value) {
    return null;
  }
  const parsed = new Date(value);
  return Number.isNaN(parsed.getTime()) ? null : parsed.getTime();
};

const formatValue = (value: unknown): string => {
  if (value == null || value === "") {
    return "-";
  }
  if (typeof value === "object") {
    return formatJsonText(value);
  }
  return String(value);
};

const Section = ({
  title,
  children
}: {
  title: string;
  children: ReactNode;
}) => {
  return (
    <Paper variant="outlined" sx={{ borderRadius: 1, p: 2 }}>
      <Typography component="h2" sx={{ fontSize: 18, fontWeight: 700, mb: 1.5 }}>
        {title}
      </Typography>
      {children}
    </Paper>
  );
};

const MetricTiles = ({ counts }: { counts: Record<string, number> }) => {
  const items = [
    ["Location chunks", counts.location_chunks || 0],
    ["Health chunks", counts.health_chunks || 0],
    ["Runtime log chunks", counts.runtime_log_chunks || 0],
    ["Snapshots", counts.device_snapshots || 0]
  ];

  return (
    <Box sx={{ display: "grid", gap: 1.5, gridTemplateColumns: "repeat(auto-fit, minmax(160px, 1fr))" }}>
      {items.map(([label, value]) => (
        <Paper key={label} variant="outlined" sx={{ borderRadius: 1, p: 1.5 }}>
          <Typography sx={{ color: "text.secondary", fontSize: 12 }}>{label}</Typography>
          <Typography sx={{ fontSize: 26, fontWeight: 700 }}>{value}</Typography>
        </Paper>
      ))}
    </Box>
  );
};

const DeviceSummary = ({ device, diagnostics, mapLatest }: {
  device: AdminRecord;
  diagnostics: AdminRecord | null;
  mapLatest: AdminRecord | null;
}) => {
  const latestAppState = diagnostics?.latest_app_state || {};
  const latestLocationState = diagnostics?.latest_location_state || {};
  const fields = [
    ["Device ID", device.id],
    ["Owner", device.owner_display_name || device.owner_user_id],
    ["Stable key", device.stable_device_key],
    ["Kind", device.device_kind],
    ["Platform", device.platform],
    ["Vendor", device.vendor],
    ["Model", device.model],
    ["OS", device.os_version],
    ["App version", device.app_version],
    ["Status", device.status],
    ["Last seen", formatDateTime(device.last_seen_at)],
    ["Last location", formatDateTime(device.last_location_at || mapLatest?.latest_location_at)],
    ["Last health", formatDateTime(device.last_health_at || diagnostics?.latest_health_at)],
    ["Last log", formatDateTime(device.last_log_at || diagnostics?.latest_log_at)],
    ["Policy revision", latestAppState.serverPolicyRevision],
    ["Policy status", latestAppState.serverPolicyStatus],
    ["Policy applied", formatDateTime(latestAppState.serverPolicyAppliedAtIso)],
    ["GPS interval", latestLocationState.gpsIntervalSeconds == null ? null : `${latestLocationState.gpsIntervalSeconds} sec`],
    ["Upload interval", latestAppState.uploadIntervalSeconds == null ? null : `${latestAppState.uploadIntervalSeconds} sec`]
  ];

  return (
    <Box sx={{ display: "grid", gap: 1, gridTemplateColumns: "repeat(auto-fit, minmax(220px, 1fr))" }}>
      {fields.map(([label, value]) => (
        <Box key={label} sx={{ minWidth: 0 }}>
          <Typography sx={{ color: "text.secondary", fontSize: 12 }}>{label}</Typography>
          <Typography sx={{ fontSize: 14, overflowWrap: "anywhere" }}>{formatValue(value)}</Typography>
        </Box>
      ))}
    </Box>
  );
};

const toNumber = (value: unknown): number | null => {
  if (value == null || value === "") {
    return null;
  }
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
};

const chartOptions: Array<{ key: ChartVisibilityKey; label: string }> = [
  { key: "heartRate", label: "HR" },
  { key: "spo2", label: "SpO2" },
  { key: "steps", label: "Steps" },
  { key: "battery", label: "Battery" },
  { key: "gpsPoints", label: "GPS points" },
  { key: "gpsAccuracy", label: "GPS accuracy" }
];

const defaultChartVisibility: ChartVisibilityState = {
  battery: true,
  gpsAccuracy: true,
  gpsPoints: true,
  heartRate: true,
  spo2: true,
  steps: true
};

const chartVisibilityStorageKey = "watch-guard-admin.device-chart-visibility";

const buildDeviceDataQuery = (
  scope: DeviceScopeMode,
  filters: {
    appVersion: string;
    packageName: string;
    sourceDeviceId: string;
    status: string;
  }
): string => {
  const query = new URLSearchParams({ scope });
  if (filters.sourceDeviceId.trim()) {
    query.set("sourceDeviceId", filters.sourceDeviceId.trim());
  }
  if (filters.appVersion.trim()) {
    query.set("appVersion", filters.appVersion.trim());
  }
  if (filters.packageName.trim()) {
    query.set("packageName", filters.packageName.trim());
  }
  if (filters.status.trim()) {
    query.set("status", filters.status.trim());
  }
  return query.toString();
};

const uniqueDeviceValues = (devices: AdminRecord[], key: string): string[] => {
  return Array.from(
    new Set(
      devices
        .map((device) => String(device[key] || "").trim())
        .filter(Boolean)
    )
  ).sort((left, right) => left.localeCompare(right));
};

const deviceRecordLabel = (device: AdminRecord): string => {
  return [
    device.label || device.id,
    device.app_version || "no app",
    device.package_name || "no package",
    device.status || "no status"
  ].join(" · ");
};

const getInitialChartVisibility = (): ChartVisibilityState => {
  try {
    const raw = window.localStorage.getItem(chartVisibilityStorageKey);
    const parsed = raw ? JSON.parse(raw) : {};
    return chartOptions.reduce<ChartVisibilityState>(
      (result, { key }) => ({
        ...result,
        [key]: typeof parsed?.[key] === "boolean" ? parsed[key] : defaultChartVisibility[key]
      }),
      { ...defaultChartVisibility }
    );
  } catch {
    return { ...defaultChartVisibility };
  }
};

const closestHealthForTimestamp = (
  timestamp: string | null,
  healthPoints: ChartPoint[]
): { point: ChartPoint; deltaMin: number } | null => {
  if (!timestamp) {
    return null;
  }
  const targetMs = Date.parse(timestamp);
  if (!Number.isFinite(targetMs)) {
    return null;
  }

  let closest: ChartPoint | null = null;
  let closestDistance = Number.POSITIVE_INFINITY;
  for (const point of healthPoints) {
    const pointMs = Date.parse(point.timestamp);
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
        deltaMin: Math.round(closestDistance / 60000)
      }
    : null;
};

const LineChart = ({
  title,
  points,
  selectedRange,
  series
}: {
  title: string;
  points: ChartPoint[];
  selectedRange: TimeRange | null;
  series: Array<{ key: string; label: string; color: string }>;
}) => {
  const width = 720;
  const height = 220;
  const paddingX = 42;
  const paddingTop = 30;
  const paddingBottom = 42;
  const drawableWidth = width - paddingX * 2;
  const drawableHeight = height - paddingTop - paddingBottom;
  const normalizedPoints = points
    .map((point) => ({
      point,
      timestampMs: Date.parse(point.timestamp)
    }))
    .filter(({ timestampMs }) => Number.isFinite(timestampMs))
    .sort((a, b) => a.timestampMs - b.timestampMs);
  const selectedPoints = selectedRange
    ? normalizedPoints.filter(({ timestampMs }) => timestampMs >= selectedRange.startMs && timestampMs <= selectedRange.endMs)
    : normalizedPoints;
  const numericValues = normalizedPoints.flatMap(({ point }) =>
    series
      .map(({ key }) => toNumber(point[key]))
      .filter((value): value is number => value != null)
  );
  const selectedNumericValues = selectedPoints.flatMap(({ point }) =>
    series
      .map(({ key }) => toNumber(point[key]))
      .filter((value): value is number => value != null)
  );

  if (normalizedPoints.length === 0 || numericValues.length === 0) {
    return (
      <Paper variant="outlined" sx={{ borderRadius: 1, p: 1.5 }}>
        <Typography sx={{ fontWeight: 700, mb: 1 }}>{title}</Typography>
        <Typography sx={{ color: "text.secondary", fontSize: 14 }}>
          No numeric chart values in {normalizedPoints.length} loaded rows
        </Typography>
      </Paper>
    );
  }

  const rawMinValue = Math.min(...numericValues);
  const rawMaxValue = Math.max(...numericValues);
  const minValue = rawMinValue === rawMaxValue ? rawMinValue - 1 : rawMinValue;
  const maxValue = rawMinValue === rawMaxValue ? rawMaxValue + 1 : rawMaxValue;
  const valueRange = maxValue - minValue || 1;
  const chartStartMs = normalizedPoints[0].timestampMs;
  const chartEndMs = normalizedPoints[normalizedPoints.length - 1].timestampMs;
  const timeRange = chartEndMs - chartStartMs || 1;
  const xForTime = (timestampMs: number) =>
    paddingX + (normalizedPoints.length <= 1 ? drawableWidth / 2 : ((timestampMs - chartStartMs) / timeRange) * drawableWidth);
  const yForValue = (value: number) =>
    paddingTop + drawableHeight - ((value - minValue) / valueRange) * drawableHeight;
  const selectionStartMs = selectedRange ? Math.max(selectedRange.startMs, chartStartMs) : chartStartMs;
  const selectionEndMs = selectedRange ? Math.min(selectedRange.endMs, chartEndMs) : chartEndMs;
  const hasSelectionOverlay = selectionEndMs >= selectionStartMs;
  const selectionX = xForTime(selectionStartMs);
  const selectionWidth = Math.max(2, xForTime(selectionEndMs) - selectionX);
  const midMs = chartStartMs + timeRange / 2;

  return (
    <Paper variant="outlined" sx={{ borderRadius: 1, p: 1.5 }}>
      <Stack direction="row" justifyContent="space-between" gap={1} sx={{ mb: 0.5 }}>
        <Typography sx={{ fontWeight: 700 }}>{title}</Typography>
        <Typography sx={{ color: "text.secondary", fontSize: 12, textAlign: "right" }}>
          {selectedNumericValues.length} / {numericValues.length} values
        </Typography>
      </Stack>
      <Typography sx={{ color: "text.secondary", fontSize: 12 }}>
        Selected: {formatRange(selectedRange)}
      </Typography>
      <Box component="svg" viewBox={`0 0 ${width} ${height}`} sx={{ display: "block", width: "100%" }}>
        {hasSelectionOverlay ? (
          <rect
            fill="#fef3c7"
            height={drawableHeight}
            opacity="0.8"
            width={selectionWidth}
            x={selectionX}
            y={paddingTop}
          />
        ) : null}
        <line x1={paddingX} x2={width - paddingX} y1={height - paddingBottom} y2={height - paddingBottom} stroke="#d1d5db" />
        <line x1={paddingX} x2={paddingX} y1={paddingTop} y2={height - paddingBottom} stroke="#d1d5db" />
        <text x={paddingX} y={22} fontSize="12" fill="#4b5563">
          {rawMaxValue.toFixed(1)}
        </text>
        <text x={paddingX} y={height - paddingBottom + 18} fontSize="12" fill="#4b5563">
          {rawMinValue.toFixed(1)}
        </text>
        {series.map(({ key, color }) => {
          const allCoordinates = normalizedPoints
            .map(({ point, timestampMs }) => {
              const value = toNumber(point[key]);
              return value == null ? null : `${xForTime(timestampMs)},${yForValue(value)}`;
            })
            .filter((coordinate): coordinate is string => coordinate != null)
            .join(" ");
          const selectedCoordinates = selectedPoints
            .map(({ point, timestampMs }) => {
              const value = toNumber(point[key]);
              return value == null ? null : {
                coordinate: `${xForTime(timestampMs)},${yForValue(value)}`,
                x: xForTime(timestampMs),
                y: yForValue(value)
              };
            })
            .filter((coordinate): coordinate is { coordinate: string; x: number; y: number } => coordinate != null);
          return (
            <g key={key}>
              <polyline
                fill="none"
                opacity="0.25"
                points={allCoordinates}
                stroke={color}
                strokeLinecap="round"
                strokeLinejoin="round"
                strokeWidth="2"
              />
              <polyline
                fill="none"
                points={selectedCoordinates.map(({ coordinate }) => coordinate).join(" ")}
                stroke={color}
                strokeLinecap="round"
                strokeLinejoin="round"
                strokeWidth="3"
              />
              {selectedCoordinates.map(({ x, y }, index) => (
                <circle cx={x} cy={y} fill={color} key={`${key}:${index}`} r="5" stroke="#ffffff" strokeWidth="1.5" />
              ))}
            </g>
          );
        })}
        <text x={paddingX} y={height - 8} fontSize="11" fill="#64748b">
          {formatShortDateTime(chartStartMs)}
        </text>
        <text x={width / 2} y={height - 8} fontSize="11" fill="#64748b" textAnchor="middle">
          {formatShortDateTime(midMs)}
        </text>
        <text x={width - paddingX} y={height - 8} fontSize="11" fill="#64748b" textAnchor="end">
          {formatShortDateTime(chartEndMs)}
        </text>
      </Box>
      <Stack direction="row" flexWrap="wrap" gap={1.5}>
        {series.map(({ key, label, color }) => (
          <Stack key={key} direction="row" alignItems="center" gap={0.75}>
            <Box sx={{ bgcolor: color, borderRadius: 0.5, height: 10, width: 10 }} />
            <Typography sx={{ fontSize: 12 }}>{label}</Typography>
          </Stack>
        ))}
      </Stack>
    </Paper>
  );
};

const coordinatesFromGeometry = (geometry: GeoGeometry): number[][] => {
  if (!geometry) {
    return [];
  }
  if (geometry.type === "Point") {
    return [geometry.coordinates];
  }
  return geometry.coordinates;
};

const FallbackMap = ({ geojson }: { geojson: GeoJsonResponse | null }) => {
  const featureCoordinates = geojson?.features.flatMap((feature) => coordinatesFromGeometry(feature.geometry)) || [];
  const coordinates = geojson?.fallbackCoordinates?.length
    ? geojson.fallbackCoordinates
    : featureCoordinates;

  if (!coordinates.length) {
    return <JsonBlock value={geojson || { features: [] }} />;
  }

  const lons = coordinates.map((coordinate) => coordinate[0]);
  const lats = coordinates.map((coordinate) => coordinate[1]);
  const minLon = Math.min(...lons);
  const maxLon = Math.max(...lons);
  const minLat = Math.min(...lats);
  const maxLat = Math.max(...lats);
  const lonRange = maxLon - minLon || 1;
  const latRange = maxLat - minLat || 1;
  const width = 720;
  const height = 320;
  const padding = 22;
  const project = ([lon, lat]: number[]) => {
    const x = padding + ((lon - minLon) / lonRange) * (width - padding * 2);
    const y = padding + (1 - (lat - minLat) / latRange) * (height - padding * 2);
    return `${x},${y}`;
  };

  return (
    <Box>
      <Box
        component="svg"
        viewBox={`0 0 ${width} ${height}`}
        sx={{ bgcolor: "#f8fafc", border: "1px solid #cbd5e1", borderRadius: 1, display: "block", width: "100%" }}
      >
        {geojson?.features.map((feature, index) => {
          const projected = coordinatesFromGeometry(feature.geometry).map(project);
          if (projected.length === 1) {
            const [cx, cy] = projected[0].split(",").map(Number);
            return <circle key={feature.id || index} cx={cx} cy={cy} fill="#2563eb" r="5" />;
          }
          return (
            <polyline
              key={feature.id || index}
              fill="none"
              points={projected.join(" ")}
              stroke={index === 0 ? "#dc2626" : "#2563eb"}
              strokeLinecap="round"
              strokeLinejoin="round"
              strokeWidth={index === 0 ? 3 : 2}
            />
          );
        })}
      </Box>
      <Typography sx={{ color: "text.secondary", fontSize: 12, mt: 1 }}>
        {coordinates.length} coordinates, {minLat.toFixed(6)}:{minLon.toFixed(6)} to{" "}
        {maxLat.toFixed(6)}:{maxLon.toFixed(6)}
      </Typography>
    </Box>
  );
};

const geojsonFromLocationChunks = (
  deviceId: string,
  chunks: AdminRecord[]
): GeoJsonResponse => {
  const sortedChunks = [...chunks].sort((a, b) => {
    return Date.parse(a.recorded_start_at || a.recorded_end_at || "") -
      Date.parse(b.recorded_start_at || b.recorded_end_at || "");
  });
  const features: GeoFeature[] = [];
  let previousTimestampMs: number | null = null;

  sortedChunks.forEach((chunk, chunkIndex) => {
    if (!Array.isArray(chunk.points)) {
      return;
    }

    chunk.points.forEach((point: AdminRecord, pointIndex: number) => {
      const lon = toNumber(point.lon ?? point.longitude);
      const lat = toNumber(point.lat ?? point.latitude);
      if (lon == null || lat == null) {
        return;
      }

      const timestamp = point.t || null;
      const timestampMs = timestamp ? Date.parse(timestamp) : Number.NaN;
      const gapSec =
        previousTimestampMs != null && Number.isFinite(timestampMs)
          ? Math.max(0, Math.round((timestampMs - previousTimestampMs) / 1000))
          : 0;
      if (Number.isFinite(timestampMs)) {
        previousTimestampMs = timestampMs;
      }

      features.push({
        type: "Feature",
        id: `${chunk.id}:point:${pointIndex}`,
        geometry: {
          type: "Point",
          coordinates: [lon, lat]
        },
        properties: {
          kind: "point",
          chunk_id: chunk.id,
          chunk_key: chunk.chunk_key,
          chunk_sort: chunkIndex,
          point_index: pointIndex,
          source_device_id: chunk.device_id || chunk.source_device_id || null,
          source_app_version: chunk.source_app_version || null,
          source_package_name: chunk.source_package_name || null,
          source_device_label: chunk.source_device_label || null,
          source_device_status: chunk.source_device_status || null,
          timestamp,
          gap_sec: gapSec,
          accuracy_m: toNumber(point.acc ?? point.accuracy),
          provider: point.p ?? point.provider ?? null,
          speed: toNumber(point.sp ?? point.speed),
          altitude: toNumber(point.alt ?? point.altitude),
          bearing: toNumber(point.bearing),
          recorded_start_at: chunk.recorded_start_at,
          recorded_end_at: chunk.recorded_end_at
        }
      });
    });
  });

  return {
    type: "FeatureCollection",
    device_id: deviceId,
    features,
    fallbackCoordinates: features
      .map((feature) => feature.geometry?.type === "Point" ? feature.geometry.coordinates : null)
      .filter((coordinate): coordinate is number[] => coordinate != null)
  };
};

const buildCoordinateRows = (
  geojson: GeoJsonResponse,
  healthPoints: ChartPoint[],
  hrWindowMinutes: number
): CoordinateRow[] => {
  return geojson.features
    .map((feature, index) => {
      if (feature.geometry?.type !== "Point") {
        return null;
      }
      const [lon, lat] = feature.geometry.coordinates;
      if (!Number.isFinite(lon) || !Number.isFinite(lat)) {
        return null;
      }

      const timestamp = feature.properties?.timestamp ? String(feature.properties.timestamp) : null;
      const health = closestHealthForTimestamp(timestamp, healthPoints);
      return {
        accuracyM: toNumber(feature.properties?.accuracy_m),
        battery: toNumber(health?.point.battery),
        chunkId: feature.properties?.chunk_id ? String(feature.properties.chunk_id) : null,
        healthDeltaMin: health?.deltaMin ?? null,
        heartRate: toNumber(health?.point.heart_rate),
        id: String(feature.id || `point:${index}`),
        lat,
        lon,
        matchedHealth: health != null && health.deltaMin <= hrWindowMinutes,
        provider: feature.properties?.provider ? String(feature.properties.provider) : null,
        sourceAppVersion: feature.properties?.source_app_version ? String(feature.properties.source_app_version) : null,
        sourceDeviceId: feature.properties?.source_device_id ? String(feature.properties.source_device_id) : null,
        sourceDeviceLabel: feature.properties?.source_device_label ? String(feature.properties.source_device_label) : null,
        sourcePackageName: feature.properties?.source_package_name ? String(feature.properties.source_package_name) : null,
        spo2: toNumber(health?.point.spo2),
        steps: toNumber(health?.point.steps),
        timestamp
      };
    })
    .filter((row): row is CoordinateRow => row != null);
};

const getChunkRange = (chunks: AdminRecord[]): TimeRange | null => {
  const starts = chunks
    .map((chunk) => Date.parse(chunk.recorded_start_at || chunk.recorded_end_at || ""))
    .filter(Number.isFinite);
  const ends = chunks
    .map((chunk) => Date.parse(chunk.recorded_end_at || chunk.recorded_start_at || ""))
    .filter(Number.isFinite);

  if (!starts.length || !ends.length) {
    return null;
  }

  return {
    startMs: Math.min(...starts),
    endMs: Math.max(...ends)
  };
};

const getDataRange = (
  chunks: AdminRecord[],
  healthPoints: ChartPoint[]
): TimeRange | null => {
  const values = [
    ...chunks.flatMap((chunk) => [chunk.recorded_start_at, chunk.recorded_end_at]),
    ...healthPoints.map((point) => point.timestamp)
  ]
    .map((value) => Date.parse(String(value || "")))
    .filter(Number.isFinite);

  if (!values.length) {
    return null;
  }

  return {
    startMs: Math.min(...values),
    endMs: Math.max(...values)
  };
};

const getHealthRange = (healthPoints: ChartPoint[]): TimeRange | null => {
  const values = healthPoints
    .map((point) => Date.parse(point.timestamp))
    .filter(Number.isFinite);

  if (!values.length) {
    return null;
  }

  return {
    startMs: Math.min(...values),
    endMs: Math.max(...values)
  };
};

const pointInRange = (point: ChartPoint, range: TimeRange | null): boolean => {
  if (!range) {
    return true;
  }
  const timestampMs = Date.parse(point.timestamp);
  return Number.isFinite(timestampMs) && timestampMs >= range.startMs && timestampMs <= range.endMs;
};

const overlapsRange = (row: AdminRecord, range: TimeRange | null): boolean => {
  if (!range) {
    return true;
  }
  const rowStart = Date.parse(row.recorded_start_at || row.recorded_at || row.created_at || "");
  const rowEnd = Date.parse(row.recorded_end_at || row.recorded_at || row.created_at || "");
  if (!Number.isFinite(rowStart) || !Number.isFinite(rowEnd)) {
    return false;
  }
  return rowStart <= range.endMs && rowEnd >= range.startMs;
};

const RecentTable = ({
  rows,
  columns,
  selectedId,
  onSelect
}: {
  rows: AdminRecord[];
  columns: string[];
  selectedId?: string;
  onSelect?: (id: string) => void;
}) => {
  if (!rows.length) {
    return <Typography sx={{ color: "text.secondary", fontSize: 14 }}>No records</Typography>;
  }

  return (
    <Box sx={{ overflowX: "auto" }}>
      <Table size="small">
        <TableHead>
          <TableRow>
            {columns.map((column) => (
              <TableCell key={column}>{column}</TableCell>
            ))}
          </TableRow>
        </TableHead>
        <TableBody>
          {rows.map((row) => (
            <TableRow
              hover={Boolean(onSelect)}
              key={row.id}
              onClick={() => onSelect?.(row.id)}
              selected={row.id === selectedId}
              sx={{ cursor: onSelect ? "pointer" : "default" }}
            >
              {columns.map((column) => (
                <TableCell key={column}>{column.includes("_at") ? formatDateTime(row[column]) : formatValue(row[column])}</TableCell>
              ))}
            </TableRow>
          ))}
        </TableBody>
      </Table>
    </Box>
  );
};

const LocationChunksTable = ({
  rows,
  selectedIds,
  onClear,
  onRowClick,
  onSelectAll
}: {
  rows: AdminRecord[];
  selectedIds: string[];
  onClear: () => void;
  onRowClick: (id: string, index: number, shiftKey: boolean) => void;
  onSelectAll: () => void;
}) => {
  const selectedSet = new Set(selectedIds);

  if (!rows.length) {
    return <Typography sx={{ color: "text.secondary", fontSize: 14 }}>No records</Typography>;
  }

  return (
    <Stack spacing={1}>
      <Stack direction="row" gap={1}>
        <Button onClick={onSelectAll} size="small" variant="outlined">
          Select all loaded
        </Button>
        <Button onClick={onClear} size="small" variant="outlined">
          Clear
        </Button>
        <Typography sx={{ alignSelf: "center", color: "text.secondary", fontSize: 13 }}>
          {selectedIds.length} / {rows.length} chunks
        </Typography>
      </Stack>
      <Typography sx={{ color: "text.secondary", fontSize: 13 }}>
        Click a row to toggle one chunk. Shift-click another row to select the full time group between them; selected text is highlighted.
      </Typography>

      <Box sx={{ maxHeight: 360, overflow: "auto" }}>
        <Table size="small" stickyHeader>
          <TableHead>
            <TableRow>
              {[
                "id",
                "device_id",
                "source_app_version",
                "source_package_name",
                "recorded_start_at",
                "recorded_end_at",
                "point_count",
                "max_accuracy_m"
              ].map((column) => (
                <TableCell key={column}>{column}</TableCell>
              ))}
            </TableRow>
          </TableHead>
          <TableBody>
            {rows.map((row, index) => {
              const selected = selectedSet.has(row.id);
              return (
                <TableRow
                  hover
                  key={row.id}
                  onClick={(event) => onRowClick(row.id, index, event.shiftKey)}
                  selected={selected}
                  sx={{
                    cursor: "pointer",
                    ...(selected
                      ? {
                          "& .MuiTableCell-root": { fontWeight: 700 },
                          bgcolor: "rgba(37, 99, 235, 0.08)"
                        }
                      : {})
                  }}
                >
                  {[
                    "id",
                    "device_id",
                    "source_app_version",
                    "source_package_name",
                    "recorded_start_at",
                    "recorded_end_at",
                    "point_count",
                    "max_accuracy_m"
                  ].map((column) => (
                    <TableCell key={column}>
                      {column.includes("_at") ? formatDateTime(row[column]) : formatValue(row[column])}
                    </TableCell>
                  ))}
                </TableRow>
              );
            })}
          </TableBody>
        </Table>
      </Box>
    </Stack>
  );
};

const SelectionSummary = ({
  coordinateRows,
  healthPoints,
  locationChunks,
  runtimeLogs
}: {
  coordinateRows: CoordinateRow[];
  healthPoints: ChartPoint[];
  locationChunks: AdminRecord[];
  runtimeLogs: AdminRecord[];
}) => {
  const matchedCoordinates = coordinateRows.filter((row) => row.matchedHealth).length;
  const weakMatches = coordinateRows.filter((row) => row.healthDeltaMin != null && !row.matchedHealth).length;
  const items = [
    ["GPS chunks", locationChunks.length],
    ["GPS points", coordinateRows.length],
    ["Health in range", healthPoints.length],
    ["GPS + Health", matchedCoordinates],
    ["Weak health links", weakMatches],
    ["Runtime logs", runtimeLogs.length]
  ];

  return (
    <Box sx={{ display: "grid", gap: 1, gridTemplateColumns: "repeat(auto-fit, minmax(140px, 1fr))" }}>
      {items.map(([label, value]) => (
        <Paper key={label} variant="outlined" sx={{ borderRadius: 1, p: 1.25 }}>
          <Typography sx={{ color: "text.secondary", fontSize: 12 }}>{label}</Typography>
          <Typography sx={{ fontSize: 20, fontWeight: 800 }}>{value}</Typography>
        </Paper>
      ))}
    </Box>
  );
};

const SelectedCoordinatesTable = ({
  rows,
  hrWindowMinutes
}: {
  rows: CoordinateRow[];
  hrWindowMinutes: number;
}) => {
  if (!rows.length) {
    return <Typography sx={{ color: "text.secondary", fontSize: 14 }}>No selected GPS points</Typography>;
  }

  return (
    <Stack spacing={1}>
      <Typography sx={{ color: "text.secondary", fontSize: 13 }}>
        Selected GPS rows. Health is linked to the nearest GPS point; red rows are inside +/- {hrWindowMinutes} min,
        purple rows are outside that window.
      </Typography>
      <Box sx={{ maxHeight: 340, overflow: "auto" }}>
        <Table size="small" stickyHeader>
          <TableHead>
            <TableRow>
              {[
                "time",
                "lat",
                "lon",
                "accuracy",
                "health delta",
                "HR",
                "SpO2",
                "steps",
                "battery",
                "source device",
                "app version",
                "chunk"
              ].map((column) => (
                <TableCell key={column}>{column}</TableCell>
              ))}
            </TableRow>
          </TableHead>
          <TableBody>
            {rows.map((row) => {
              const hasHealth = row.healthDeltaMin != null;
              return (
                <TableRow
                  key={row.id}
                  sx={{
                    bgcolor: row.matchedHealth
                      ? "rgba(220, 38, 38, 0.08)"
                      : hasHealth
                        ? "rgba(124, 58, 237, 0.08)"
                        : "transparent"
                  }}
                >
                  <TableCell>{formatDateTime(row.timestamp)}</TableCell>
                  <TableCell>{row.lat.toFixed(6)}</TableCell>
                  <TableCell>{row.lon.toFixed(6)}</TableCell>
                  <TableCell>{row.accuracyM == null ? "-" : `${row.accuracyM} m`}</TableCell>
                  <TableCell>
                    {row.healthDeltaMin == null
                      ? "-"
                      : row.matchedHealth
                        ? `${row.healthDeltaMin} min`
                        : `${row.healthDeltaMin} min outside`}
                  </TableCell>
                  <TableCell>{row.heartRate == null ? "-" : row.heartRate}</TableCell>
                  <TableCell>{row.spo2 == null ? "-" : row.spo2}</TableCell>
                  <TableCell>{row.steps == null ? "-" : row.steps}</TableCell>
                  <TableCell>{row.battery == null ? "-" : `${row.battery}%`}</TableCell>
                  <TableCell>{row.sourceDeviceLabel || row.sourceDeviceId || "-"}</TableCell>
                  <TableCell>{row.sourceAppVersion || "-"}</TableCell>
                  <TableCell>{row.chunkId || "-"}</TableCell>
                </TableRow>
              );
            })}
          </TableBody>
        </Table>
      </Box>
    </Stack>
  );
};

const policyFormFromResponse = (policy: AdminRecord | null): PolicyFormState => {
  const modules = policy?.modules || {};
  const notice = policy?.notice || {};
  return {
    revision: String(policy?.revision || ""),
    latestSyncSeconds: String(policy?.latestSyncSeconds ?? 30),
    gpsIntervalSeconds: String(policy?.gpsIntervalSeconds ?? 30),
    gpsAccuracyTargetM: String(policy?.gpsAccuracyTargetM ?? 150),
    gpsRetryPoorAccuracySeconds: String(policy?.gpsRetryPoorAccuracySeconds ?? 30),
    gpsMinDistanceM: String(policy?.gpsMinDistanceM ?? 50),
    uploadIntervalSeconds: String(policy?.uploadIntervalSeconds ?? 30),
    uploadMaxChunkSize: String(policy?.uploadMaxChunkSize ?? 30),
    appUpdateCheckIntervalSeconds: String(policy?.appUpdateCheckIntervalSeconds ?? 60),
    appUpdateMetadataUrl: String(policy?.appUpdateMetadataUrl || ""),
    gps: modules.gps !== false,
    healthConnect: modules.healthConnect !== false,
    ble: modules.ble !== false,
    upload: modules.upload !== false,
    appUpdate: modules.appUpdate !== false,
    appUpdateAutoDownload: policy?.appUpdateAutoDownload !== false,
    appUpdateAutoInstall: policy?.appUpdateAutoInstall !== false,
    noticeId: String(notice.id || ""),
    noticeTitle: String(notice.title || ""),
    noticeBody: String(notice.body || "")
  };
};

const numberField = (value: string, fallback: number): number => {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? Math.round(parsed) : fallback;
};

const policyPayloadFromForm = (form: PolicyFormState): AdminRecord => {
  const revision = form.revision.trim() || `admin-policy-${new Date().toISOString()}`;
  const noticeBody = form.noticeBody.trim();
  return {
    revision,
    latestSyncSeconds: numberField(form.latestSyncSeconds, 30),
    gpsIntervalSeconds: numberField(form.gpsIntervalSeconds, 30),
    gpsAccuracyTargetM: numberField(form.gpsAccuracyTargetM, 150),
    gpsRetryPoorAccuracySeconds: numberField(form.gpsRetryPoorAccuracySeconds, 30),
    gpsMinDistanceM: numberField(form.gpsMinDistanceM, 50),
    uploadIntervalSeconds: numberField(form.uploadIntervalSeconds, 30),
    uploadMaxChunkSize: numberField(form.uploadMaxChunkSize, 30),
    appUpdateCheckIntervalSeconds: numberField(form.appUpdateCheckIntervalSeconds, 60),
    appUpdateMetadataUrl: form.appUpdateMetadataUrl.trim(),
    appUpdateAutoDownload: form.appUpdateAutoDownload,
    appUpdateAutoInstall: form.appUpdateAutoInstall,
    modules: {
      gps: form.gps,
      healthConnect: form.healthConnect,
      ble: form.ble,
      upload: form.upload,
      appUpdate: form.appUpdate
    },
    notice: noticeBody
      ? {
          id: form.noticeId.trim() || revision,
          title: form.noticeTitle.trim() || "Watch Guard",
          body: noticeBody
        }
      : null
  };
};

const policyPreset = (
  current: PolicyFormState,
  mode: "fast" | "normal" | "battery" | "paused"
): PolicyFormState => {
  const stamp = new Date().toISOString();
  if (mode === "fast") {
    return {
      ...current,
      revision: `fast-${stamp}`,
      latestSyncSeconds: "30",
      gpsIntervalSeconds: "5",
      gpsAccuracyTargetM: "150",
      gpsRetryPoorAccuracySeconds: "30",
      gpsMinDistanceM: "0",
      uploadIntervalSeconds: "5",
      uploadMaxChunkSize: "30",
      appUpdateCheckIntervalSeconds: "60",
      gps: true,
      healthConnect: true,
      ble: true,
      upload: true,
      appUpdate: true,
      noticeId: `fast-${stamp}`,
      noticeTitle: "Watch Guard",
      noticeBody: "Сервер активировал быстрый сбор данных."
    };
  }
  if (mode === "battery") {
    return {
      ...current,
      revision: `battery-${stamp}`,
      latestSyncSeconds: "300",
      gpsIntervalSeconds: "300",
      gpsAccuracyTargetM: "250",
      gpsRetryPoorAccuracySeconds: "120",
      gpsMinDistanceM: "100",
      uploadIntervalSeconds: "120",
      uploadMaxChunkSize: "30",
      appUpdateCheckIntervalSeconds: "600",
      gps: true,
      healthConnect: true,
      ble: true,
      upload: true,
      appUpdate: true,
      noticeId: `battery-${stamp}`,
      noticeTitle: "Watch Guard",
      noticeBody: "Сервер перевёл приложение в экономный режим сбора."
    };
  }
  if (mode === "paused") {
    return {
      ...current,
      revision: `paused-${stamp}`,
      gps: false,
      healthConnect: false,
      ble: false,
      upload: true,
      appUpdate: true,
      noticeId: `paused-${stamp}`,
      noticeTitle: "Watch Guard",
      noticeBody: "Сервер временно остановил сбор GPS и health/watch данных."
    };
  }
  return {
    ...current,
    revision: `normal-${stamp}`,
    latestSyncSeconds: "30",
    gpsIntervalSeconds: "30",
    gpsAccuracyTargetM: "150",
    gpsRetryPoorAccuracySeconds: "30",
    gpsMinDistanceM: "50",
    uploadIntervalSeconds: "30",
    uploadMaxChunkSize: "30",
    appUpdateCheckIntervalSeconds: "60",
    gps: true,
    healthConnect: true,
    ble: true,
    upload: true,
    appUpdate: true,
    noticeId: `normal-${stamp}`,
    noticeTitle: "Watch Guard",
    noticeBody: "Сервер вернул приложение в обычный режим сбора."
  };
};

const PolicyEditor = ({ deviceId }: { deviceId: string }) => {
  const notify = useNotify();
  const [form, setForm] = useState<PolicyFormState>(() => policyFormFromResponse(null));
  const [rawPolicy, setRawPolicy] = useState<AdminRecord | null>(null);
  const [isLoading, setIsLoading] = useState(true);
  const [isSaving, setIsSaving] = useState(false);
  const policyUrl = `${adminApiUrl}/devices/${encodeURIComponent(deviceId)}/policy`;

  const loadPolicy = () => {
    setIsLoading(true);
    adminHttpClient(policyUrl)
      .then(({ json }) => {
        const policy = (json?.policy || null) as AdminRecord | null;
        setRawPolicy(policy);
        setForm(policyFormFromResponse(policy));
      })
      .catch((error) => {
        notify(error?.message || "Failed to load policy", { type: "warning" });
      })
      .finally(() => setIsLoading(false));
  };

  useEffect(() => {
    loadPolicy();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [policyUrl]);

  const updateField = (key: keyof PolicyFormState, value: string | boolean) => {
    setForm((current) => ({ ...current, [key]: value }));
  };

  const savePolicy = () => {
    setIsSaving(true);
    adminHttpClient(policyUrl, {
      method: "PATCH",
      body: JSON.stringify({ policy: policyPayloadFromForm(form) })
    })
      .then(({ json }) => {
        const policy = (json?.policy || null) as AdminRecord | null;
        setRawPolicy(policy);
        setForm(policyFormFromResponse(policy));
        notify("Policy saved", { type: "success" });
      })
      .catch((error) => {
        notify(error?.message || "Failed to save policy", { type: "warning" });
      })
      .finally(() => setIsSaving(false));
  };

  const applyPreset = (mode: "fast" | "normal" | "battery" | "paused") => {
    setForm((current) => policyPreset(current, mode));
  };

  const numericFields: Array<[keyof PolicyFormState, string, string]> = [
    ["latestSyncSeconds", "Watch refresh stale after", "sec"],
    ["gpsIntervalSeconds", "GPS capture interval", "sec"],
    ["gpsAccuracyTargetM", "GPS accuracy", "m"],
    ["gpsRetryPoorAccuracySeconds", "Poor accuracy retry", "sec"],
    ["gpsMinDistanceM", "GPS min distance", "m"],
    ["uploadIntervalSeconds", "Upload interval", "sec"],
    ["uploadMaxChunkSize", "Max chunk", "rows"],
    ["appUpdateCheckIntervalSeconds", "Update check", "sec"]
  ];

  if (isLoading) {
    return <Loading />;
  }

  return (
    <Stack spacing={2}>
      <Stack direction="row" flexWrap="wrap" gap={1}>
        <Button onClick={() => applyPreset("fast")} size="small" variant="contained">
          Fast collect
        </Button>
        <Button onClick={() => applyPreset("normal")} size="small" variant="outlined">
          Normal
        </Button>
        <Button onClick={() => applyPreset("battery")} size="small" variant="outlined">
          Battery saver
        </Button>
        <Button color="warning" onClick={() => applyPreset("paused")} size="small" variant="outlined">
          Pause sensors
        </Button>
      </Stack>

      <Box sx={{ display: "grid", gap: 1, gridTemplateColumns: "repeat(auto-fit, minmax(180px, 1fr))" }}>
        {[
          ["Policy revision", form.revision || "-"],
          ["Watch refresh", form.ble || form.healthConnect ? `${form.latestSyncSeconds} sec` : "off"],
          ["GPS capture", form.gps ? `${form.gpsIntervalSeconds} sec` : "off"],
          ["Local queue upload", form.upload ? `${form.uploadIntervalSeconds} sec` : "off"],
          ["Max chunk", form.uploadMaxChunkSize],
          ["Health Connect", form.healthConnect ? "on" : "off"],
          ["BLE/watch", form.ble ? "on" : "off"]
        ].map(([label, value]) => (
          <Paper key={label} variant="outlined" sx={{ borderRadius: 1, p: 1.25 }}>
            <Typography sx={{ color: "text.secondary", fontSize: 12 }}>{label}</Typography>
            <Typography sx={{ fontSize: 14, fontWeight: 700, overflowWrap: "anywhere" }}>{value}</Typography>
          </Paper>
        ))}
      </Box>

      <Box sx={{ display: "grid", gap: 1.5, gridTemplateColumns: "repeat(auto-fit, minmax(180px, 1fr))" }}>
        <TextField
          label="Revision"
          onChange={(event) => updateField("revision", event.target.value)}
          size="small"
          value={form.revision}
        />
        {numericFields.map(([key, label, suffix]) => (
          <TextField
            helperText={suffix}
            key={key}
            label={label}
            onChange={(event) => updateField(key, event.target.value)}
            size="small"
            type="number"
            value={form[key] as string}
          />
        ))}
        <TextField
          label="APK metadata URL"
          onChange={(event) => updateField("appUpdateMetadataUrl", event.target.value)}
          size="small"
          value={form.appUpdateMetadataUrl}
        />
      </Box>

      <Stack direction="row" flexWrap="wrap" gap={1}>
        {([
          ["gps", "GPS"],
          ["healthConnect", "Health Connect"],
          ["ble", "BLE/watch"],
          ["upload", "Upload"],
          ["appUpdate", "App update"],
          ["appUpdateAutoDownload", "Auto download"],
          ["appUpdateAutoInstall", "Auto install"]
        ] as Array<[keyof PolicyFormState, string]>).map(([key, label]) => (
          <FormControlLabel
            control={
              <Switch
                checked={Boolean(form[key])}
                onChange={(event) => updateField(key, event.target.checked)}
              />
            }
            key={key}
            label={label}
          />
        ))}
      </Stack>

      <Box sx={{ display: "grid", gap: 1.5, gridTemplateColumns: "repeat(auto-fit, minmax(220px, 1fr))" }}>
        <TextField
          label="Notice ID"
          onChange={(event) => updateField("noticeId", event.target.value)}
          size="small"
          value={form.noticeId}
        />
        <TextField
          label="Notice title"
          onChange={(event) => updateField("noticeTitle", event.target.value)}
          size="small"
          value={form.noticeTitle}
        />
        <TextField
          label="Notice body"
          multiline
          onChange={(event) => updateField("noticeBody", event.target.value)}
          size="small"
          value={form.noticeBody}
        />
      </Box>

      <Stack direction="row" gap={1}>
        <Button disabled={isSaving} onClick={savePolicy} variant="contained">
          Save policy
        </Button>
        <Button disabled={isSaving} onClick={loadPolicy} variant="outlined">
          Reload
        </Button>
      </Stack>

      <JsonBlock value={rawPolicy || {}} />
    </Stack>
  );
};

export const DeviceShow = () => {
  const { id } = useParams();
  const redirect = useRedirect();
  const deviceId = id ? decodeURIComponent(id) : "";
  const [deviceScope, setDeviceScope] = useState<DeviceScopeMode>("linked");
  const [sourceDeviceIdFilter, setSourceDeviceIdFilter] = useState("");
  const [appVersionFilter, setAppVersionFilter] = useState("");
  const [packageNameFilter, setPackageNameFilter] = useState("");
  const [statusFilter, setStatusFilter] = useState("");
  const deviceDataQuery = useMemo(
    () => buildDeviceDataQuery(deviceScope, {
      appVersion: appVersionFilter,
      packageName: packageNameFilter,
      sourceDeviceId: sourceDeviceIdFilter,
      status: statusFilter
    }),
    [appVersionFilter, deviceScope, packageNameFilter, sourceDeviceIdFilter, statusFilter]
  );
  const detailUrl = deviceId ? `${adminApiUrl}/devices/${encodeURIComponent(deviceId)}?scope=${deviceScope}` : null;
  const healthUrl = deviceId
    ? `${adminApiUrl}/charts/devices/${encodeURIComponent(deviceId)}/health?limit=500&${deviceDataQuery}`
    : null;
  const locationUrl = deviceId
    ? `${adminApiUrl}/charts/devices/${encodeURIComponent(deviceId)}/location-volume?limit=240&${deviceDataQuery}`
    : null;
  const locationChunksUrl = deviceId
    ? `${adminApiUrl}/devices/${encodeURIComponent(deviceId)}/location-chunks?page=1&perPage=50&sort=recorded_end_at&order=DESC&${deviceDataQuery}`
    : null;
  const runtimeLogChunksUrl = deviceId
    ? `${adminApiUrl}/devices/${encodeURIComponent(deviceId)}/runtime-log-chunks?page=1&perPage=100&sort=recorded_end_at&order=DESC&${deviceDataQuery}`
    : null;
  const detail = useAdminFetch<DeviceDetailResponse>(detailUrl);
  const health = useAdminFetch<ChartResponse>(healthUrl);
  const location = useAdminFetch<ChartResponse>(locationUrl);
  const locationChunks = useAdminFetch<AdminRecord[]>(locationChunksUrl);
  const runtimeLogChunks = useAdminFetch<AdminRecord[]>(runtimeLogChunksUrl);
  const [selectedChunkIds, setSelectedChunkIds] = useState<string[]>([]);
  const [lastSelectedChunkIndex, setLastSelectedChunkIndex] = useState<number | null>(null);
  const [selectionInitialized, setSelectionInitialized] = useState(false);
  const [timeRangeInitialized, setTimeRangeInitialized] = useState(false);
  const [timeFrom, setTimeFrom] = useState("");
  const [timeTo, setTimeTo] = useState("");
  const [gapThresholdMinutes, setGapThresholdMinutes] = useState(5);
  const [hrWindowMinutes, setHrWindowMinutes] = useState(2);
  const [visibleCharts, setVisibleCharts] = useState<ChartVisibilityState>(() => getInitialChartVisibility());

  useEffect(() => {
    setSelectedChunkIds([]);
    setLastSelectedChunkIndex(null);
    setSelectionInitialized(false);
    setTimeRangeInitialized(false);
    setTimeFrom("");
    setTimeTo("");
  }, [appVersionFilter, deviceId, deviceScope, packageNameFilter, sourceDeviceIdFilter, statusFilter]);

  useEffect(() => {
    try {
      window.localStorage.setItem(chartVisibilityStorageKey, JSON.stringify(visibleCharts));
    } catch {
      // Ignore localStorage failures in private browsing or locked-down WebViews.
    }
  }, [visibleCharts]);

  const loadedLocationChunks = useMemo(() => {
    return locationChunks.data != null
      ? locationChunks.data
      : detail.data?.recent.locationChunks || [];
  }, [detail.data, locationChunks.data]);

  const loadedRuntimeLogChunks = useMemo(() => {
    return runtimeLogChunks.data != null
      ? runtimeLogChunks.data
      : detail.data?.recent.runtimeLogChunks || [];
  }, [detail.data, runtimeLogChunks.data]);
  const allHealthPoints = health.data?.points || [];
  const scopedDevices = detail.data?.scope?.devices || [];
  const appVersionOptions = useMemo(
    () => uniqueDeviceValues(scopedDevices, "app_version"),
    [scopedDevices]
  );
  const packageNameOptions = useMemo(
    () => uniqueDeviceValues(scopedDevices, "package_name"),
    [scopedDevices]
  );
  const statusOptions = useMemo(
    () => uniqueDeviceValues(scopedDevices, "status"),
    [scopedDevices]
  );
  useEffect(() => {
    const ids = new Set(scopedDevices.map((device) => String(device.id || "")));
    if (sourceDeviceIdFilter && !ids.has(sourceDeviceIdFilter)) {
      setSourceDeviceIdFilter("");
    }
  }, [scopedDevices, sourceDeviceIdFilter]);
  useEffect(() => {
    if (appVersionFilter && appVersionOptions.length && !appVersionOptions.includes(appVersionFilter)) {
      setAppVersionFilter("");
    }
    if (packageNameFilter && packageNameOptions.length && !packageNameOptions.includes(packageNameFilter)) {
      setPackageNameFilter("");
    }
    if (statusFilter && statusOptions.length && !statusOptions.includes(statusFilter)) {
      setStatusFilter("");
    }
  }, [
    appVersionFilter,
    appVersionOptions,
    packageNameFilter,
    packageNameOptions,
    statusFilter,
    statusOptions
  ]);
  const dataRange = useMemo(
    () => getDataRange(loadedLocationChunks, allHealthPoints),
    [allHealthPoints, loadedLocationChunks]
  );
  const gpsRange = useMemo(
    () => getChunkRange(loadedLocationChunks),
    [loadedLocationChunks]
  );
  const healthRange = useMemo(
    () => getHealthRange(allHealthPoints),
    [allHealthPoints]
  );

  useEffect(() => {
    if (!timeRangeInitialized && dataRange) {
      setTimeFrom(toDateTimeInputValue(dataRange.startMs));
      setTimeTo(toDateTimeInputValue(dataRange.endMs));
      setTimeRangeInitialized(true);
    }
  }, [dataRange, timeRangeInitialized]);

  useEffect(() => {
    if (!selectionInitialized && loadedLocationChunks.length) {
      setSelectedChunkIds(loadedLocationChunks.map((chunk) => chunk.id));
      setSelectionInitialized(true);
    }
  }, [loadedLocationChunks, selectionInitialized]);

  const selectedLocationChunks = useMemo(() => {
    const selectedSet = new Set(selectedChunkIds);
    return loadedLocationChunks.filter((chunk) => selectedSet.has(chunk.id));
  }, [loadedLocationChunks, selectedChunkIds]);
  const selectedTimeRange = useMemo(() => {
    const startMs = parseDateTimeInputMs(timeFrom);
    const endMs = parseDateTimeInputMs(timeTo);
    if (startMs == null || endMs == null) {
      return dataRange;
    }
    return {
      startMs: Math.min(startMs, endMs),
      endMs: Math.max(startMs, endMs)
    };
  }, [dataRange, timeFrom, timeTo]);

  const activeLocationChunks = selectionInitialized
    ? selectedLocationChunks
    : loadedLocationChunks;
  const timeFilteredLocationChunks = useMemo(() => {
    return activeLocationChunks.filter((chunk) => overlapsRange(chunk, selectedTimeRange));
  }, [activeLocationChunks, selectedTimeRange]);
  const selectionRange = useMemo(
    () => selectedTimeRange || getChunkRange(timeFilteredLocationChunks),
    [selectedTimeRange, timeFilteredLocationChunks]
  );
  const selectedHealthPoints = useMemo(() => {
    return allHealthPoints.filter((point) => pointInRange(point, selectionRange));
  }, [allHealthPoints, selectionRange]);
  const allLocationChartPoints = location.data?.points || [];
  const selectedRuntimeLogChunks = useMemo(() => {
    return loadedRuntimeLogChunks.filter((row) => overlapsRange(row, selectionRange));
  }, [loadedRuntimeLogChunks, selectionRange]);

  const mapGeojson = useMemo(
    () => geojsonFromLocationChunks(deviceId, timeFilteredLocationChunks),
    [deviceId, timeFilteredLocationChunks]
  );
  const selectedCoordinateRows = useMemo(
    () => buildCoordinateRows(mapGeojson, selectedHealthPoints, hrWindowMinutes),
    [hrWindowMinutes, mapGeojson, selectedHealthPoints]
  );

  const toggleChart = (key: ChartVisibilityKey, checked: boolean) => {
    setVisibleCharts((current) => ({
      ...current,
      [key]: checked
    }));
  };

  const applyTimeRange = (range: TimeRange | null) => {
    if (!range) {
      return;
    }
    setTimeFrom(toDateTimeInputValue(range.startMs));
    setTimeTo(toDateTimeInputValue(range.endMs));
    setTimeRangeInitialized(true);
  };

  const applyTimeRangeForIds = (ids: string[]) => {
    const selectedSet = new Set(ids);
    applyTimeRange(getChunkRange(loadedLocationChunks.filter((chunk) => selectedSet.has(chunk.id))));
  };

  const selectAllLocationChunks = () => {
    const ids = loadedLocationChunks.map((chunk) => chunk.id);
    setSelectedChunkIds(ids);
    setSelectionInitialized(true);
    setLastSelectedChunkIndex(null);
    applyTimeRangeForIds(ids);
  };

  const clearLocationChunks = () => {
    setSelectedChunkIds([]);
    setSelectionInitialized(true);
    setLastSelectedChunkIndex(null);
  };

  const handleLocationChunkClick = (id: string, index: number, shiftKey: boolean) => {
    setSelectionInitialized(true);
    if (shiftKey && lastSelectedChunkIndex != null) {
      const start = Math.min(lastSelectedChunkIndex, index);
      const end = Math.max(lastSelectedChunkIndex, index);
      const nextIds = loadedLocationChunks.slice(start, end + 1).map((chunk) => chunk.id);
      setSelectedChunkIds(nextIds);
      applyTimeRangeForIds(nextIds);
      setLastSelectedChunkIndex(index);
      return;
    }

    setSelectedChunkIds((current) => {
      const nextIds = current.includes(id)
        ? current.filter((item) => item !== id)
        : [...current, id];
      applyTimeRangeForIds(nextIds);
      return nextIds;
    });
    setLastSelectedChunkIndex(index);
  };

  if (detail.isLoading) {
    return <Loading />;
  }

  if (detail.error || !detail.data) {
    return <Box sx={{ p: 2 }}>{detail.error || "Device not found"}</Box>;
  }

  const deviceLabel =
    detail.data.device.label ||
    [detail.data.device.vendor, detail.data.device.model].filter(Boolean).join(" ") ||
    deviceId;

  return (
    <Box sx={{ display: "grid", gap: 2, p: 2 }}>
      <Title title={`Device ${deviceLabel}`} />
      <Stack direction="row" justifyContent="space-between" spacing={2}>
        <Box>
          <Typography component="h1" sx={{ fontSize: 24, fontWeight: 800 }}>
            {deviceLabel}
          </Typography>
          <Typography sx={{ color: "text.secondary", overflowWrap: "anywhere" }}>
            {deviceId}
          </Typography>
        </Box>
        <Button variant="outlined" onClick={() => redirect("edit", "devices", deviceId)}>
          Edit
        </Button>
      </Stack>

      <Section title="Data scope">
        <Stack spacing={1.5}>
          <Stack direction="row" flexWrap="wrap" gap={1}>
            {([
              ["single", "Only this device"],
              ["linked", "Linked phone"],
              ["owner", "Whole owner"]
            ] as Array<[DeviceScopeMode, string]>).map(([scope, label]) => (
              <Button
                key={scope}
                onClick={() => setDeviceScope(scope)}
                size="small"
                variant={deviceScope === scope ? "contained" : "outlined"}
              >
                {label}
              </Button>
            ))}
          </Stack>
          <Box sx={{ display: "grid", gap: 1.5, gridTemplateColumns: "repeat(auto-fit, minmax(180px, 1fr))" }}>
            <FormControl size="small">
              <InputLabel id="device-data-select-label">Device record</InputLabel>
              <Select
                label="Device record"
                labelId="device-data-select-label"
                onChange={(event) => setSourceDeviceIdFilter(String(event.target.value))}
                value={sourceDeviceIdFilter}
              >
                <MenuItem value="">All included devices</MenuItem>
                {scopedDevices.map((device) => (
                  <MenuItem key={device.id} value={String(device.id)}>
                    {deviceRecordLabel(device)}
                  </MenuItem>
                ))}
              </Select>
            </FormControl>
            <FormControl size="small">
              <InputLabel id="app-version-select-label">App version</InputLabel>
              <Select
                label="App version"
                labelId="app-version-select-label"
                onChange={(event) => setAppVersionFilter(String(event.target.value))}
                value={appVersionFilter}
              >
                <MenuItem value="">All app versions</MenuItem>
                {appVersionOptions.map((value) => (
                  <MenuItem key={value} value={value}>
                    {value}
                  </MenuItem>
                ))}
              </Select>
            </FormControl>
            <FormControl size="small">
              <InputLabel id="package-select-label">Package</InputLabel>
              <Select
                label="Package"
                labelId="package-select-label"
                onChange={(event) => setPackageNameFilter(String(event.target.value))}
                value={packageNameFilter}
              >
                <MenuItem value="">All packages</MenuItem>
                {packageNameOptions.map((value) => (
                  <MenuItem key={value} value={value}>
                    {value}
                  </MenuItem>
                ))}
              </Select>
            </FormControl>
            <FormControl size="small">
              <InputLabel id="status-select-label">Status</InputLabel>
              <Select
                label="Status"
                labelId="status-select-label"
                onChange={(event) => setStatusFilter(String(event.target.value))}
                value={statusFilter}
              >
                <MenuItem value="">All statuses</MenuItem>
                {statusOptions.map((value) => (
                  <MenuItem key={value} value={value}>
                    {value}
                  </MenuItem>
                ))}
              </Select>
            </FormControl>
          </Box>
          <Typography sx={{ color: "text.secondary", fontSize: 13 }}>
            Loaded after filters: {loadedLocationChunks.length} GPS chunks, {allHealthPoints.length} health samples, {loadedRuntimeLogChunks.length} runtime chunks.
          </Typography>
          <Box sx={{ maxHeight: 260, overflow: "auto" }}>
            <Table size="small" stickyHeader>
              <TableHead>
                <TableRow>
                  {["use", "device", "app", "package", "status", "last_seen"].map((column) => (
                    <TableCell key={column}>{column}</TableCell>
                  ))}
                </TableRow>
              </TableHead>
              <TableBody>
                <TableRow selected={sourceDeviceIdFilter === ""}>
                  <TableCell>
                    <Button
                      onClick={() => setSourceDeviceIdFilter("")}
                      size="small"
                      variant={sourceDeviceIdFilter === "" ? "contained" : "outlined"}
                    >
                      All
                    </Button>
                  </TableCell>
                  <TableCell colSpan={5}>All device records included by the selected scope</TableCell>
                </TableRow>
                {scopedDevices.map((device) => {
                  const selected = sourceDeviceIdFilter === String(device.id);
                  return (
                    <TableRow hover key={device.id} selected={selected}>
                      <TableCell>
                        <Button
                          onClick={() => setSourceDeviceIdFilter(String(device.id))}
                          size="small"
                          variant={selected ? "contained" : "outlined"}
                        >
                          {selected ? "Selected" : "Use"}
                        </Button>
                      </TableCell>
                      <TableCell>{device.label || device.id}</TableCell>
                      <TableCell>{device.app_version || "-"}</TableCell>
                      <TableCell>{device.package_name || "-"}</TableCell>
                      <TableCell>{device.status || "-"}</TableCell>
                      <TableCell>{formatDateTime(device.last_seen_at)}</TableCell>
                    </TableRow>
                  );
                })}
              </TableBody>
            </Table>
          </Box>
        </Stack>
      </Section>

      <MetricTiles counts={detail.data.counts} />

      <Section title="Device">
        <DeviceSummary
          device={detail.data.device}
          diagnostics={detail.data.diagnostics}
          mapLatest={detail.data.mapLatest}
        />
      </Section>

      <Section title="Runtime policy">
        <PolicyEditor deviceId={deviceId} />
      </Section>

      <Stack spacing={1.5}>
        <Stack direction="row" flexWrap="wrap" gap={1}>
          {chartOptions.map(({ key, label }) => (
            <FormControlLabel
              control={
                <Switch
                  checked={visibleCharts[key]}
                  onChange={(event) => toggleChart(key, event.target.checked)}
                  size="small"
                />
              }
              key={key}
              label={label}
            />
          ))}
        </Stack>
        <Typography sx={{ color: "text.secondary", fontSize: 13 }}>
          The pale line shows all loaded data. The filled band and bold line show the selected time range: {formatRange(selectionRange)}.
        </Typography>
        <Box sx={{ display: "grid", gap: 2, gridTemplateColumns: "repeat(auto-fit, minmax(320px, 1fr))" }}>
          {visibleCharts.heartRate ? (
            <LineChart
              points={allHealthPoints}
              selectedRange={selectionRange}
              series={[{ key: "heart_rate", label: "HR", color: "#dc2626" }]}
              title="Heart rate"
            />
          ) : null}
          {visibleCharts.spo2 ? (
            <LineChart
              points={allHealthPoints}
              selectedRange={selectionRange}
              series={[{ key: "spo2", label: "SpO2", color: "#2563eb" }]}
              title="SpO2"
            />
          ) : null}
          {visibleCharts.steps ? (
            <LineChart
              points={allHealthPoints}
              selectedRange={selectionRange}
              series={[{ key: "steps", label: "Steps", color: "#16a34a" }]}
              title="Steps"
            />
          ) : null}
          {visibleCharts.battery ? (
            <LineChart
              points={allHealthPoints}
              selectedRange={selectionRange}
              series={[{ key: "battery", label: "Battery", color: "#ca8a04" }]}
              title="Battery"
            />
          ) : null}
          {visibleCharts.gpsPoints ? (
            <LineChart
              points={allLocationChartPoints}
              selectedRange={selectionRange}
              series={[{ key: "point_count", label: "Points", color: "#7c3aed" }]}
              title="GPS points"
            />
          ) : null}
          {visibleCharts.gpsAccuracy ? (
            <LineChart
              points={allLocationChartPoints}
              selectedRange={selectionRange}
              series={[
                { key: "min_accuracy_m", label: "Min accuracy", color: "#0891b2" },
                { key: "max_accuracy_m", label: "Max accuracy", color: "#ea580c" }
              ]}
              title="GPS accuracy"
            />
          ) : null}
        </Box>
      </Stack>

      <Section title="GPS map">
        <Stack spacing={1.5}>
          <Box sx={{ display: "grid", gap: 2, gridTemplateColumns: "minmax(240px, 420px) repeat(auto-fit, minmax(220px, 1fr))" }}>
            <Box>
              <Typography sx={{ fontSize: 13, fontWeight: 700 }}>Selected time range</Typography>
              <Stack spacing={1} sx={{ mt: 1 }}>
                <TextField
                  InputLabelProps={{ shrink: true }}
                  label="From"
                  onChange={(event) => {
                    setTimeFrom(event.target.value);
                    setTimeRangeInitialized(true);
                  }}
                  size="small"
                  type="datetime-local"
                  value={timeFrom}
                />
                <TextField
                  InputLabelProps={{ shrink: true }}
                  label="To"
                  onChange={(event) => {
                    setTimeTo(event.target.value);
                    setTimeRangeInitialized(true);
                  }}
                  size="small"
                  type="datetime-local"
                  value={timeTo}
                />
              </Stack>
              <Stack direction="row" flexWrap="wrap" gap={1} sx={{ mt: 1 }}>
                <Button onClick={() => applyTimeRange(dataRange)} size="small" variant="outlined">
                  All data
                </Button>
                <Button onClick={() => applyTimeRange(gpsRange)} size="small" variant="outlined">
                  GPS span
                </Button>
                <Button onClick={() => applyTimeRange(healthRange)} size="small" variant="outlined">
                  Health span
                </Button>
              </Stack>
              <Typography sx={{ color: "text.secondary", fontSize: 13 }}>
                {timeFilteredLocationChunks.length} GPS chunks, {mapGeojson.fallbackCoordinates.length} GPS points,{" "}
                {selectedHealthPoints.length} health points, {selectedRuntimeLogChunks.length} runtime chunks
              </Typography>
            </Box>

            <Box>
              <Typography sx={{ fontSize: 13, fontWeight: 700 }}>
                Gap threshold: {gapThresholdMinutes} min
              </Typography>
              <Slider
                marks={[
                  { value: 1, label: "1" },
                  { value: 30, label: "30" },
                  { value: 60, label: "60" }
                ]}
                max={60}
                min={1}
                onChange={(_, value) => setGapThresholdMinutes(Array.isArray(value) ? value[0] : value)}
                size="small"
                value={gapThresholdMinutes}
                valueLabelDisplay="auto"
              />
            </Box>

            <Box>
              <Typography sx={{ fontSize: 13, fontWeight: 700 }}>
                HR match window: +/- {hrWindowMinutes} min
              </Typography>
              <Slider
                marks={[
                  { value: 1, label: "1" },
                  { value: 30, label: "30" },
                  { value: 60, label: "60" }
                ]}
                max={60}
                min={1}
                onChange={(_, value) => setHrWindowMinutes(Array.isArray(value) ? value[0] : value)}
                size="small"
                value={hrWindowMinutes}
                valueLabelDisplay="auto"
              />
            </Box>
          </Box>

          <SelectionSummary
            coordinateRows={selectedCoordinateRows}
            healthPoints={selectedHealthPoints}
            locationChunks={timeFilteredLocationChunks}
            runtimeLogs={selectedRuntimeLogChunks}
          />

          {locationChunks.isLoading ? (
            <Loading />
          ) : (
            <DeviceTrackMap
              fallback={<FallbackMap geojson={mapGeojson} />}
              gapThresholdMinutes={gapThresholdMinutes}
              geojson={mapGeojson}
              healthPoints={selectedHealthPoints}
              hrWindowMinutes={hrWindowMinutes}
            />
          )}

          <SelectedCoordinatesTable rows={selectedCoordinateRows} hrWindowMinutes={hrWindowMinutes} />
        </Stack>
      </Section>

      <Section title="Location chunks">
        <LocationChunksTable
          onClear={clearLocationChunks}
          onRowClick={handleLocationChunkClick}
          onSelectAll={selectAllLocationChunks}
          rows={loadedLocationChunks}
          selectedIds={selectedChunkIds}
        />
      </Section>

      <Section title="Health chunks">
        <RecentTable
          columns={["id", "chunk_key", "recorded_start_at", "recorded_end_at", "sample_count"]}
          rows={detail.data.recent.healthChunks}
        />
      </Section>

      <Section title="Runtime logs">
        <RecentTable
          columns={["id", "chunk_key", "recorded_start_at", "recorded_end_at", "event_count", "max_level"]}
          rows={selectedRuntimeLogChunks}
        />
      </Section>

      <Section title="Snapshots">
        <RecentTable
          columns={["id", "snapshot_key", "recorded_at", "created_at"]}
          rows={detail.data.recent.snapshots}
        />
      </Section>

      <Section title="Raw JSON">
        <JsonBlock value={detail.data} />
      </Section>
    </Box>
  );
};
