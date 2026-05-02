import db from "../database/connection";
import { ApiError } from "../middleware/error-handler";
import { DeviceRow, MAX_CHUNK_ITEMS, resolveDevice, verifyDeviceKeyIfConfigured } from "./devices.service";
import { updateCursor } from "./sync-cursors.service";
import { sourceAppIdentityFromPayload } from "./source-app-identity";
import { chunkKeyFor } from "../utils/ids";
import {
  asArray,
  asObject,
  cleanText,
  compactUndefined,
  jsonbParam,
  JsonObject,
  numberOrNull,
  textOr
} from "../utils/json";
import { maxIso, minIso, toIso } from "../utils/time";

const requireChunkSize = (items: unknown[], label: string): void => {
  if (items.length === 0) {
    throw new ApiError(`${label} chunk is empty`, 400);
  }
  if (items.length > MAX_CHUNK_ITEMS) {
    throw new ApiError(`${label} chunk is too large. Max ${MAX_CHUNK_ITEMS} items`, 400);
  }
};

const normalizeLocationPoint = (item: unknown): JsonObject | null => {
  const raw = asObject(item);
  const lat = numberOrNull(raw.lat ?? raw.latitude);
  const lon = numberOrNull(raw.lon ?? raw.lng ?? raw.longitude);
  if (lat == null || lon == null) {
    return null;
  }
  if (lat < -90 || lat > 90 || lon < -180 || lon > 180) {
    return null;
  }
  return {
    t: toIso(raw.t ?? raw.time ?? raw.measuredAtIso ?? raw.measured_at_iso ?? raw.measuredAt),
    lat,
    lon,
    acc: numberOrNull(raw.acc ?? raw.accuracyM ?? raw.accuracy_m),
    p: cleanText(raw.p ?? raw.provider) ?? undefined,
    sp: numberOrNull(raw.speedMps ?? raw.speed_mps),
    alt: numberOrNull(raw.altitudeM ?? raw.altitude_m),
    bearing: numberOrNull(raw.bearingDeg ?? raw.bearing_deg)
  };
};

export const storeLocationChunk = async (payload: JsonObject): Promise<JsonObject> => {
  const body = asObject(payload);
  const device: DeviceRow = await resolveDevice(body);
  await verifyDeviceKeyIfConfigured(device.id, body.deviceKey ?? body.device_key);
  const sourceApp = sourceAppIdentityFromPayload(body);

  const points = asArray(body.points)
    .map(normalizeLocationPoint)
    .filter((item): item is JsonObject => item != null)
    .map(compactUndefined);
  requireChunkSize(points, "location");

  const times = points.map((point) => String(point.t));
  const latitudes = points.map((point) => Number(point.lat));
  const longitudes = points.map((point) => Number(point.lon));
  const accuracies = points
    .map((point) => numberOrNull(point.acc))
    .filter((item): item is number => item != null);
  const chunkKey = textOr(body.chunkKey ?? body.chunk_key, chunkKeyFor(device.id, "location", points));
  const startAt = toIso(body.recordedStartAt ?? body.recorded_start_at, minIso(times));
  const endAt = toIso(body.recordedEndAt ?? body.recorded_end_at, maxIso(times));
  const bbox = {
    minLat: Math.min(...latitudes),
    minLon: Math.min(...longitudes),
    maxLat: Math.max(...latitudes),
    maxLon: Math.max(...longitudes)
  };
  const pathGeojson = {
    type: "LineString",
    coordinates: points.map((point) => [Number(point.lon), Number(point.lat)])
  };

  const rows = await db.query<{ id: string }>(
    `INSERT INTO location_chunks (
       owner_user_id, device_id, chunk_key, source_adapter_id, source_app_version, source_package_name, recorded_start_at, recorded_end_at,
       point_count, first_latitude, first_longitude, last_latitude, last_longitude,
       min_accuracy_m, max_accuracy_m, bbox, path_geojson, points, meta
     ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16::jsonb, $17::jsonb, $18::jsonb, $19::jsonb)
     ON CONFLICT (device_id, chunk_key)
     DO UPDATE SET
       source_adapter_id = EXCLUDED.source_adapter_id,
       source_app_version = EXCLUDED.source_app_version,
       source_package_name = EXCLUDED.source_package_name,
       recorded_start_at = EXCLUDED.recorded_start_at,
       recorded_end_at = EXCLUDED.recorded_end_at,
       received_at = CURRENT_TIMESTAMP,
       point_count = EXCLUDED.point_count,
       first_latitude = EXCLUDED.first_latitude,
       first_longitude = EXCLUDED.first_longitude,
       last_latitude = EXCLUDED.last_latitude,
       last_longitude = EXCLUDED.last_longitude,
       min_accuracy_m = EXCLUDED.min_accuracy_m,
       max_accuracy_m = EXCLUDED.max_accuracy_m,
       bbox = EXCLUDED.bbox,
       path_geojson = EXCLUDED.path_geojson,
       points = EXCLUDED.points,
       meta = location_chunks.meta || EXCLUDED.meta,
       updated_at = CURRENT_TIMESTAMP
     RETURNING id`,
    [
      device.owner_user_id,
      device.id,
      chunkKey,
      textOr(body.sourceAdapterId ?? body.source_adapter_id, "gps"),
      sourceApp.sourceAppVersion,
      sourceApp.sourcePackageName,
      startAt,
      endAt,
      points.length,
      latitudes[0],
      longitudes[0],
      latitudes[latitudes.length - 1],
      longitudes[longitudes.length - 1],
      accuracies.length ? Math.min(...accuracies) : null,
      accuracies.length ? Math.max(...accuracies) : null,
      jsonbParam(bbox),
      jsonbParam(pathGeojson),
      jsonbParam(points),
      jsonbParam(asObject(body.meta))
    ]
  );

  await db.query(
    `UPDATE devices SET last_seen_at = CURRENT_TIMESTAMP, last_location_at = $2, updated_at = CURRENT_TIMESTAMP WHERE id = $1`,
    [device.id, endAt]
  );
  await updateCursor(device.id, "location", chunkKey);

  return { chunkId: rows[0].id, chunkKey, pointCount: points.length };
};
