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
import { maxIso, minIso, toIso, toOptionalIso } from "../utils/time";

const DUPLICATE_POINT_RADIUS_M = 1;
const EARTH_RADIUS_M = 6371000;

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
    receivedAtIso: toOptionalIso(raw.receivedAtIso ?? raw.received_at_iso ?? raw.receivedAt ?? raw.received_at) ?? undefined,
    lat,
    lon,
    acc: numberOrNull(raw.acc ?? raw.accuracyM ?? raw.accuracy_m),
    p: cleanText(raw.p ?? raw.provider) ?? undefined,
    sourceAdapterId: cleanText(raw.sourceAdapterId ?? raw.source_adapter_id ?? raw.adapterId ?? raw.adapter_id) ?? undefined,
    legacySourceAdapterId: cleanText(raw.legacySourceAdapterId ?? raw.legacy_source_adapter_id) ?? undefined,
    localDeviceId: cleanText(raw.localDeviceId ?? raw.local_device_id) ?? undefined,
    linkedDeviceId: cleanText(
      raw.linkedDeviceId ??
      raw.linked_device_id ??
      raw.watchDeviceId ??
      raw.watch_device_id
    ) ?? undefined,
    sp: numberOrNull(raw.speedMps ?? raw.speed_mps),
    alt: numberOrNull(raw.altitudeM ?? raw.altitude_m),
    bearing: numberOrNull(raw.bearingDeg ?? raw.bearing_deg)
  };
};

const radians = (degrees: number): number => degrees * Math.PI / 180;

const locationDistanceMeters = (left: JsonObject, right: JsonObject): number => {
  const leftLat = Number(left.lat);
  const leftLon = Number(left.lon);
  const rightLat = Number(right.lat);
  const rightLon = Number(right.lon);
  const latDelta = radians(rightLat - leftLat);
  const lonDelta = radians(rightLon - leftLon);
  const a =
    Math.sin(latDelta / 2) ** 2 +
    Math.cos(radians(leftLat)) *
      Math.cos(radians(rightLat)) *
      Math.sin(lonDelta / 2) ** 2;

  return 2 * EARTH_RADIUS_M * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
};

const sameMeterLocation = (left: JsonObject, right: JsonObject): boolean => {
  return locationDistanceMeters(left, right) <= DUPLICATE_POINT_RADIUS_M;
};

const compressConsecutiveDuplicatePoints = (points: JsonObject[]) => {
  if (points.length <= 1) {
    return {
      points,
      duplicateRunCount: 0,
      droppedPointCount: 0
    };
  }

  const compressed: JsonObject[] = [];
  let duplicateRunCount = 0;
  let runStart = points[0];
  let runEnd = points[0];
  let runLength = 1;

  const flushRun = () => {
    if (runLength > 1) {
      duplicateRunCount += 1;
      compressed.push(runStart);
      if (runEnd !== runStart) {
        compressed.push(runEnd);
      }
      return;
    }
    compressed.push(runStart);
  };

  for (const point of points.slice(1)) {
    if (sameMeterLocation(runStart, point)) {
      runEnd = point;
      runLength += 1;
      continue;
    }

    flushRun();
    runStart = point;
    runEnd = point;
    runLength = 1;
  }
  flushRun();

  return {
    points: compressed,
    duplicateRunCount,
    droppedPointCount: Math.max(0, points.length - compressed.length)
  };
};

export const storeLocationChunk = async (payload: JsonObject): Promise<JsonObject> => {
  const body = asObject(payload);
  const device: DeviceRow = await resolveDevice(body);
  await verifyDeviceKeyIfConfigured(device.id, body.deviceKey ?? body.device_key);
  const sourceApp = sourceAppIdentityFromPayload(body);

  const normalizedPoints = asArray(body.points)
    .map(normalizeLocationPoint)
    .filter((item): item is JsonObject => item != null)
    .map(compactUndefined);
  requireChunkSize(normalizedPoints, "location");

  const compression = compressConsecutiveDuplicatePoints(normalizedPoints);
  const points = compression.points;

  const times = points.map((point) => String(point.t));
  const latitudes = points.map((point) => Number(point.lat));
  const longitudes = points.map((point) => Number(point.lon));
  const accuracies = points
    .map((point) => numberOrNull(point.acc))
    .filter((item): item is number => item != null);
  const chunkKey = textOr(body.chunkKey ?? body.chunk_key, chunkKeyFor(device.id, "location", normalizedPoints));
  const sourceAdapterId = textOr(body.sourceAdapterId ?? body.source_adapter_id, "phone_gps");
  const pointSourceAdapterIds = [...new Set(
    points
      .map((point) => cleanText(point.sourceAdapterId))
      .filter((item): item is string => Boolean(item))
  )].sort();
  const startAt = toIso(body.recordedStartAt ?? body.recorded_start_at, minIso(times));
  const endAt = toIso(body.recordedEndAt ?? body.recorded_end_at, maxIso(times));
  const clientSentAt = toOptionalIso(
    body.clientSentAtIso ??
    body.client_sent_at_iso ??
    body.clientSentAt ??
    body.client_sent_at ??
    body.sentAtIso ??
    body.sent_at_iso
  );
  const meta = {
    ...asObject(body.meta),
    sourceAdapterId,
    pointSourceAdapterIds,
    locationCompression: {
      algorithm: "consecutive_duplicate_first_last_v1",
      duplicateRadiusM: DUPLICATE_POINT_RADIUS_M,
      rawPointCount: normalizedPoints.length,
      storedPointCount: points.length,
      droppedPointCount: compression.droppedPointCount,
      duplicateRunCount: compression.duplicateRunCount
    }
  };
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
       owner_user_id, device_id, chunk_key, source_adapter_id, source_app_version, source_package_name, recorded_start_at, recorded_end_at, client_sent_at,
       point_count, first_latitude, first_longitude, last_latitude, last_longitude,
       min_accuracy_m, max_accuracy_m, bbox, path_geojson, points, meta
     ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17::jsonb, $18::jsonb, $19::jsonb, $20::jsonb)
     ON CONFLICT (device_id, chunk_key)
     DO UPDATE SET
       source_adapter_id = EXCLUDED.source_adapter_id,
       source_app_version = EXCLUDED.source_app_version,
       source_package_name = EXCLUDED.source_package_name,
       recorded_start_at = EXCLUDED.recorded_start_at,
       recorded_end_at = EXCLUDED.recorded_end_at,
       client_sent_at = EXCLUDED.client_sent_at,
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
      sourceAdapterId,
      sourceApp.sourceAppVersion,
      sourceApp.sourcePackageName,
      startAt,
      endAt,
      clientSentAt,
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
      jsonbParam(meta)
    ]
  );

  await db.query(
    `UPDATE devices SET last_seen_at = CURRENT_TIMESTAMP, last_location_at = $2, updated_at = CURRENT_TIMESTAMP WHERE id = $1`,
    [device.id, endAt]
  );
  await updateCursor(device.id, "location", chunkKey);

  return {
    chunkId: rows[0].id,
    chunkKey,
    pointCount: points.length,
    rawPointCount: normalizedPoints.length,
    droppedPointCount: compression.droppedPointCount
  };
};
