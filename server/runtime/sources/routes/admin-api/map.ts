import { Router } from "express";
import db from "../../database/connection";
import SchemaUtils from "../../database/schemaUtils";
import { resolveAdminDeviceScope } from "../../services/devices.service";

const router = Router();
const SCHEMA = SchemaUtils.getSchemaName();

type GeoJsonGeometry =
  | { type: "LineString"; coordinates: number[][] }
  | { type: "Point"; coordinates: number[] };

interface LocationPoint {
  t?: string;
  lat?: number | string;
  latitude?: number | string;
  lon?: number | string;
  longitude?: number | string;
  acc?: number | string;
  accuracy?: number | string;
  p?: string;
  provider?: string;
  sourceAdapterId?: string;
  source_adapter_id?: string;
  localDeviceId?: string;
  local_device_id?: string;
  linkedDeviceId?: string;
  linked_device_id?: string;
  sp?: number | string;
  speed?: number | string;
  alt?: number | string;
  altitude?: number | string;
  bearing?: number | string;
}

interface LocationChunkRow {
  id: string;
  device_id: string;
  source_adapter_id: string | null;
  source_app_version: string | null;
  source_package_name: string | null;
  source_device_label: string | null;
  source_device_status: string | null;
  chunk_key: string;
  recorded_start_at: Date;
  recorded_end_at: Date;
  point_count: number;
  first_latitude: number;
  first_longitude: number;
  last_latitude: number;
  last_longitude: number;
  min_accuracy_m: number | null;
  max_accuracy_m: number | null;
  bbox: unknown;
  path_geojson: unknown;
  points: unknown;
}

const quoteTable = (table: string): string => {
  return `${SchemaUtils.quoteIdent(SCHEMA)}.${SchemaUtils.quoteIdent(table)}`;
};

const firstValue = (value: unknown): string | undefined => {
  if (Array.isArray(value)) {
    return firstValue(value[0]);
  }
  if (value == null) {
    return undefined;
  }
  return String(value);
};

const parseLimit = (value: unknown): number => {
  const parsed = Number.parseInt(firstValue(value) || "", 10);
  if (!Number.isFinite(parsed) || parsed < 1) {
    return 20;
  }
  return Math.min(parsed, 100);
};

const parseBoolean = (value: unknown): boolean => {
  const normalized = firstValue(value)?.toLowerCase();
  return normalized === "1" || normalized === "true" || normalized === "yes";
};

const numberOrNull = (value: unknown): number | null => {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
};

const isCoordinate = (value: unknown): value is number[] => {
  return (
    Array.isArray(value) &&
    value.length >= 2 &&
    typeof value[0] === "number" &&
    typeof value[1] === "number" &&
    Number.isFinite(value[0]) &&
    Number.isFinite(value[1])
  );
};

const isLineString = (value: unknown): value is { type: "LineString"; coordinates: number[][] } => {
  return (
    Boolean(value) &&
    typeof value === "object" &&
    (value as any).type === "LineString" &&
    Array.isArray((value as any).coordinates) &&
    (value as any).coordinates.every(isCoordinate)
  );
};

const isPoint = (value: unknown): value is { type: "Point"; coordinates: number[] } => {
  return (
    Boolean(value) &&
    typeof value === "object" &&
    (value as any).type === "Point" &&
    isCoordinate((value as any).coordinates)
  );
};

const geometryFromPathGeojson = (value: unknown): GeoJsonGeometry | null => {
  if (isLineString(value) || isPoint(value)) {
    return value;
  }

  if (value && typeof value === "object" && (value as any).type === "Feature") {
    return geometryFromPathGeojson((value as any).geometry);
  }

  return null;
};

const geometryFromPoints = (row: LocationChunkRow): GeoJsonGeometry | null => {
  if (Array.isArray(row.points)) {
    const coordinates = row.points
      .map((point) => {
        if (!point || typeof point !== "object") {
          return null;
        }
        const lon = numberOrNull((point as any).lon ?? (point as any).longitude);
        const lat = numberOrNull((point as any).lat ?? (point as any).latitude);
        return lon == null || lat == null ? null : [lon, lat];
      })
      .filter((coordinate): coordinate is number[] => coordinate != null);

    if (coordinates.length > 1) {
      return { type: "LineString", coordinates };
    }
    if (coordinates.length === 1) {
      return { type: "Point", coordinates: coordinates[0] };
    }
  }

  const first = [Number(row.first_longitude), Number(row.first_latitude)];
  const last = [Number(row.last_longitude), Number(row.last_latitude)];
  if (isCoordinate(first) && isCoordinate(last)) {
    if (first[0] === last[0] && first[1] === last[1]) {
      return { type: "Point", coordinates: last };
    }
    return { type: "LineString", coordinates: [first, last] };
  }

  return null;
};

const pointFeatureFromLocationPoint = (
  row: LocationChunkRow,
  point: LocationPoint,
  index: number,
  previousTimestampMs: number | null
) => {
  const lon = numberOrNull(point.lon ?? point.longitude);
  const lat = numberOrNull(point.lat ?? point.latitude);
  if (lon == null || lat == null) {
    return null;
  }

  const timestamp = point.t || null;
  const timestampMs = timestamp ? Date.parse(timestamp) : Number.NaN;
  const gapSec =
    previousTimestampMs != null && Number.isFinite(timestampMs)
      ? Math.max(0, Math.round((timestampMs - previousTimestampMs) / 1000))
      : 0;

  return {
    type: "Feature" as const,
    id: `${row.id}:point:${index}`,
    geometry: {
      type: "Point" as const,
      coordinates: [lon, lat]
    },
    properties: {
      kind: "point",
      chunk_id: row.id,
      source_device_id: row.device_id,
      source_adapter_id: point.sourceAdapterId ?? point.source_adapter_id ?? row.source_adapter_id,
      chunk_source_adapter_id: row.source_adapter_id,
      local_device_id: point.localDeviceId ?? point.local_device_id ?? null,
      linked_device_id: point.linkedDeviceId ?? point.linked_device_id ?? null,
      source_app_version: row.source_app_version,
      source_package_name: row.source_package_name,
      source_device_label: row.source_device_label,
      source_device_status: row.source_device_status,
      chunk_key: row.chunk_key,
      point_index: index,
      timestamp,
      gap_sec: gapSec,
      accuracy_m: numberOrNull(point.acc ?? point.accuracy),
      provider: point.p ?? point.provider ?? null,
      speed: numberOrNull(point.sp ?? point.speed),
      altitude: numberOrNull(point.alt ?? point.altitude),
      bearing: numberOrNull(point.bearing),
      recorded_start_at: row.recorded_start_at,
      recorded_end_at: row.recorded_end_at
    }
  };
};

const pointFeaturesFromRow = (row: LocationChunkRow) => {
  if (!Array.isArray(row.points)) {
    return [];
  }

  let previousTimestampMs: number | null = null;
  return row.points
    .map((rawPoint, index) => {
      if (!rawPoint || typeof rawPoint !== "object") {
        return null;
      }
      const point = rawPoint as LocationPoint;
      const feature = pointFeatureFromLocationPoint(row, point, index, previousTimestampMs);
      const timestampMs = point.t ? Date.parse(point.t) : Number.NaN;
      if (Number.isFinite(timestampMs)) {
        previousTimestampMs = timestampMs;
      }
      return feature;
    })
    .filter((feature): feature is NonNullable<typeof feature> => feature != null);
};

const getCoordinates = (geometry: GeoJsonGeometry | null): number[][] => {
  if (!geometry) {
    return [];
  }
  if (geometry.type === "Point") {
    return [geometry.coordinates];
  }
  return geometry.coordinates;
};

const addDeviceInfoFilters = (
  where: string[],
  values: unknown[],
  query: Record<string, unknown>
): void => {
  const appVersion = firstValue(query.appVersion ?? query.app_version);
  const packageName = firstValue(query.packageName ?? query.package_name);
  const status = firstValue(query.status);
  const sourceDeviceId = firstValue(
    query.sourceDeviceId ?? query.source_device_id
  );

  const sourceAppVersion = "COALESCE(NULLIF(lc.source_app_version, ''), d.app_version)";
  const sourcePackageName = "COALESCE(NULLIF(lc.source_package_name, ''), d.package_name)";

  if (sourceDeviceId) {
    values.push(sourceDeviceId);
    where.push(`lc.device_id = $${values.length}`);
  }
  if (appVersion) {
    values.push(`%${appVersion}%`);
    where.push(`${sourceAppVersion} ILIKE $${values.length}`);
  }
  if (packageName) {
    values.push(`%${packageName}%`);
    where.push(`${sourcePackageName} ILIKE $${values.length}`);
  }
  if (status) {
    values.push(status);
    where.push(`d.status = $${values.length}`);
  }
};

router.get("/devices/:deviceId/location-geojson", async (req, res, next) => {
  try {
    const scope = await resolveAdminDeviceScope(req.params.deviceId, req.query.scope);
    const values: unknown[] = [scope.deviceIds];
    const where = ["lc.device_id = ANY($1::text[])"];
    const chunkId = firstValue(req.query.chunkId);
    const from = firstValue(req.query.from);
    const to = firstValue(req.query.to);
    const includePoints =
      req.query.includePoints == null
        ? true
        : parseBoolean(req.query.includePoints);

    if (chunkId) {
      values.push(chunkId);
      where.push(`lc.id = $${values.length}`);
    }

    if (from) {
      const parsed = new Date(from);
      if (!Number.isNaN(parsed.getTime())) {
        values.push(parsed);
        where.push(`lc.recorded_end_at >= $${values.length}`);
      }
    }

    if (to) {
      const parsed = new Date(to);
      if (!Number.isNaN(parsed.getTime())) {
        values.push(parsed);
        where.push(`lc.recorded_end_at <= $${values.length}`);
      }
    }
    addDeviceInfoFilters(where, values, req.query as Record<string, unknown>);

    const limit = chunkId ? 1 : parseLimit(req.query.limit);
    const rows = await db.query<LocationChunkRow>(
      `SELECT
         lc.id,
         lc.device_id,
         lc.source_adapter_id,
         COALESCE(NULLIF(lc.source_app_version, ''), d.app_version) AS source_app_version,
         COALESCE(NULLIF(lc.source_package_name, ''), d.package_name) AS source_package_name,
         d.label AS source_device_label,
         d.status AS source_device_status,
         lc.chunk_key,
         lc.recorded_start_at,
         lc.recorded_end_at,
         lc.point_count,
         lc.first_latitude,
         lc.first_longitude,
         lc.last_latitude,
         lc.last_longitude,
         lc.min_accuracy_m,
         lc.max_accuracy_m,
         lc.bbox,
         lc.path_geojson,
         lc.points
       FROM ${quoteTable("location_chunks")} lc
       JOIN ${quoteTable("devices")} d ON d.id = lc.device_id
       WHERE ${where.join(" AND ")}
       ORDER BY lc.recorded_end_at DESC
       LIMIT $${values.length + 1}`,
      [...values, limit]
    );

    const trackFeatures = rows.map((row) => {
      const geometry = geometryFromPathGeojson(row.path_geojson) || geometryFromPoints(row);
      return {
        type: "Feature" as const,
        id: row.id,
        geometry,
        properties: {
          kind: "track",
          chunk_id: row.id,
          source_device_id: row.device_id,
          source_adapter_id: row.source_adapter_id,
          source_app_version: row.source_app_version,
          source_package_name: row.source_package_name,
          source_device_label: row.source_device_label,
          source_device_status: row.source_device_status,
          chunk_key: row.chunk_key,
          recorded_start_at: row.recorded_start_at,
          recorded_end_at: row.recorded_end_at,
          point_count: row.point_count,
          min_accuracy_m: row.min_accuracy_m,
          max_accuracy_m: row.max_accuracy_m,
          bbox: row.bbox
        }
      };
    });
    const pointFeatures = includePoints ? rows.flatMap(pointFeaturesFromRow) : [];
    const features = [...trackFeatures, ...pointFeatures];

    res.json({
      type: "FeatureCollection",
      device_id: req.params.deviceId,
      scope: {
        mode: scope.scope,
        deviceIds: scope.deviceIds
      },
      features,
      fallbackCoordinates: features.flatMap((feature) => getCoordinates(feature.geometry))
    });
  } catch (error) {
    next(error);
  }
});

export default router;
