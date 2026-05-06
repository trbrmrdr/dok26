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

const requireChunkSize = (items: unknown[], label: string): void => {
  if (items.length === 0) {
    throw new ApiError(`${label} chunk is empty`, 400);
  }
  if (items.length > MAX_CHUNK_ITEMS) {
    throw new ApiError(`${label} chunk is too large. Max ${MAX_CHUNK_ITEMS} items`, 400);
  }
};

const latestValue = (items: JsonObject[], key: string): unknown => {
  for (let index = items.length - 1; index >= 0; index -= 1) {
    const value = items[index][key];
    if (value != null) {
      return value;
    }
  }
  return null;
};

const normalizeHealthSample = (item: unknown): JsonObject | null => {
  const raw = asObject(item);
  const measuredAt = toIso(raw.t ?? raw.time ?? raw.measuredAtIso ?? raw.measured_at_iso ?? raw.measuredAt);
  const sample: JsonObject = {
    t: measuredAt,
    receivedAtIso: toOptionalIso(raw.receivedAtIso ?? raw.received_at_iso ?? raw.receivedAt ?? raw.received_at),
    hr: numberOrNull(raw.hr ?? raw.heartRate ?? raw.heart_rate ?? raw.heartRateBpm ?? raw.heart_rate_bpm ?? raw.pulse ?? raw.pulseBpm),
    spo2: numberOrNull(raw.spo2 ?? raw.oxygenSaturation ?? raw.oxygen_saturation ?? raw.bloodOxygen ?? raw.blood_oxygen),
    steps: numberOrNull(raw.steps ?? raw.stepCount ?? raw.step_count),
    battery: numberOrNull(raw.battery ?? raw.batteryPct ?? raw.battery_pct ?? raw.batteryPercent ?? raw.battery_percent),
    source: cleanText(raw.source ?? raw.sourceLabel ?? raw.source_label),
    pkg: cleanText(raw.packageName ?? raw.sourcePackageName ?? raw.source_package_name),
    sourceAdapterId: cleanText(raw.sourceAdapterId ?? raw.source_adapter_id ?? raw.adapterId ?? raw.adapter_id),
    sampleMode: cleanText(raw.sampleMode ?? raw.sample_mode ?? raw.mode),
    zeppDeviceSource: cleanText(raw.zeppDeviceSource ?? raw.zepp_device_source ?? raw.deviceSource ?? raw.device_source),
    zeppAccountId: cleanText(raw.zeppAccountId ?? raw.zepp_account_id),
    zeppDeviceId: cleanText(raw.zeppDeviceId ?? raw.zepp_device_id),
    zeppAppVersion: cleanText(raw.zeppAppVersion ?? raw.zepp_app_version),
    sdkVersion: cleanText(raw.sdkVersion ?? raw.sdk_version),
    apiLevel: numberOrNull(raw.apiLevel ?? raw.api_level),
    sequence: numberOrNull(raw.sequence ?? raw.seq),
    quality: numberOrNull(raw.quality),
    retCode: numberOrNull(raw.retCode ?? raw.ret_code)
  };
  const hasValue = sample.hr != null || sample.spo2 != null || sample.steps != null || sample.battery != null;
  return hasValue ? sample : null;
};

export const storeHealthChunk = async (payload: JsonObject): Promise<JsonObject> => {
  const body = asObject(payload);
  const device: DeviceRow = await resolveDevice(body);
  await verifyDeviceKeyIfConfigured(device.id, body.deviceKey ?? body.device_key);
  const sourceApp = sourceAppIdentityFromPayload(body);

  const samples = asArray(body.samples)
    .map(normalizeHealthSample)
    .filter((item): item is JsonObject => item != null)
    .map(compactUndefined);
  requireChunkSize(samples, "health");

  const times = samples.map((sample) => String(sample.t));
  const chunkKey = textOr(body.chunkKey ?? body.chunk_key, chunkKeyFor(device.id, "health", samples));
  const sourceAdapterId = textOr(body.sourceAdapterId ?? body.source_adapter_id, "health_connect");
  const sampleSourceAdapterIds = [...new Set(
    samples
      .map((sample) => cleanText(sample.sourceAdapterId))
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
  const summary = {
    latestHeartRate: latestValue(samples, "hr"),
    latestSpo2: latestValue(samples, "spo2"),
    latestSteps: latestValue(samples, "steps"),
    latestBatteryPct: latestValue(samples, "battery"),
    heartRateCount: samples.filter((sample) => sample.hr != null).length,
    spo2Count: samples.filter((sample) => sample.spo2 != null).length,
    stepsCount: samples.filter((sample) => sample.steps != null).length,
    sourceAdapterIds: sampleSourceAdapterIds.length ? sampleSourceAdapterIds : [sourceAdapterId]
  };
  const meta = {
    ...asObject(body.meta),
    sourceAdapterId,
    sampleSourceAdapterIds
  };

  const rows = await db.query<{ id: string }>(
    `INSERT INTO health_chunks (
       owner_user_id, device_id, chunk_key, source_adapter_id, source_app_version, source_package_name, recorded_start_at, recorded_end_at, client_sent_at,
       sample_count, samples, summary, meta
     ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11::jsonb, $12::jsonb, $13::jsonb)
     ON CONFLICT (device_id, chunk_key)
     DO UPDATE SET
       source_adapter_id = EXCLUDED.source_adapter_id,
       source_app_version = EXCLUDED.source_app_version,
       source_package_name = EXCLUDED.source_package_name,
       recorded_start_at = EXCLUDED.recorded_start_at,
       recorded_end_at = EXCLUDED.recorded_end_at,
       client_sent_at = EXCLUDED.client_sent_at,
       received_at = CURRENT_TIMESTAMP,
       sample_count = EXCLUDED.sample_count,
       samples = EXCLUDED.samples,
       summary = EXCLUDED.summary,
       meta = health_chunks.meta || EXCLUDED.meta,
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
      samples.length,
      jsonbParam(samples),
      jsonbParam(summary),
      jsonbParam(meta)
    ]
  );

  await db.query(
    `UPDATE devices SET last_seen_at = CURRENT_TIMESTAMP, last_health_at = $2, updated_at = CURRENT_TIMESTAMP WHERE id = $1`,
    [device.id, endAt]
  );
  await updateCursor(device.id, "health", chunkKey);

  return { chunkId: rows[0].id, chunkKey, sampleCount: samples.length, summary };
};
