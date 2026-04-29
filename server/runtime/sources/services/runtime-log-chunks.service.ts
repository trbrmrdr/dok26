import db from "../database/connection";
import { ApiError } from "../middleware/error-handler";
import { DeviceRow, MAX_CHUNK_ITEMS, resolveDevice, verifyDeviceKeyIfConfigured } from "./devices.service";
import { updateCursor } from "./sync-cursors.service";
import { chunkKeyFor } from "../utils/ids";
import { asArray, asObject, cleanText, compactUndefined, jsonbParam, JsonObject, textOr } from "../utils/json";
import { maxIso, minIso, toIso } from "../utils/time";

const LEVEL_WEIGHT: Record<string, number> = {
  debug: 0,
  info: 1,
  warn: 2,
  error: 3,
  fatal: 4
};

const requireChunkSize = (items: unknown[], label: string): void => {
  if (items.length === 0) {
    throw new ApiError(`${label} chunk is empty`, 400);
  }
  if (items.length > MAX_CHUNK_ITEMS) {
    throw new ApiError(`${label} chunk is too large. Max ${MAX_CHUNK_ITEMS} items`, 400);
  }
};

const normalizeLogEvent = (item: unknown): JsonObject | null => {
  const raw = asObject(item);
  const message = cleanText(raw.message ?? raw.msg ?? raw.text);
  if (!message) {
    return null;
  }
  const level = cleanText(raw.level) ?? "info";
  return {
    t: toIso(raw.t ?? raw.time ?? raw.recordedAtIso ?? raw.recorded_at_iso ?? raw.recordedAt),
    level: LEVEL_WEIGHT[level] == null ? "info" : level,
    scope: cleanText(raw.scope) ?? "runtime",
    message,
    context: asObject(raw.context ?? raw.extra)
  };
};

export const storeRuntimeLogChunk = async (payload: JsonObject): Promise<JsonObject> => {
  const body = asObject(payload);
  const device: DeviceRow = await resolveDevice(body);
  await verifyDeviceKeyIfConfigured(device.id, body.deviceKey ?? body.device_key);

  const events = asArray(body.events)
    .map(normalizeLogEvent)
    .filter((item): item is JsonObject => item != null)
    .map(compactUndefined);
  requireChunkSize(events, "runtime log");

  const times = events.map((event) => String(event.t));
  const chunkKey = textOr(body.chunkKey ?? body.chunk_key, chunkKeyFor(device.id, "runtime_logs", events));
  const startAt = toIso(body.recordedStartAt ?? body.recorded_start_at, minIso(times));
  const endAt = toIso(body.recordedEndAt ?? body.recorded_end_at, maxIso(times));
  const levels = events.map((event) => String(event.level));
  const maxLevel = levels.reduce((current, nextLevel) => {
    return (LEVEL_WEIGHT[nextLevel] ?? 1) > (LEVEL_WEIGHT[current] ?? 1) ? nextLevel : current;
  }, "info");
  const scopes = [...new Set(events.map((event) => String(event.scope)))];
  const summary = {
    firstMessage: events[0]?.message ?? null,
    lastMessage: events[events.length - 1]?.message ?? null,
    errorCount: events.filter((event) => ["error", "fatal"].includes(String(event.level))).length,
    warnCount: events.filter((event) => String(event.level) === "warn").length
  };

  const rows = await db.query<{ id: string }>(
    `INSERT INTO runtime_log_chunks (
       owner_user_id, device_id, chunk_key, recorded_start_at, recorded_end_at,
       event_count, max_level, scopes, events, summary
     ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8::text[], $9::jsonb, $10::jsonb)
     ON CONFLICT (device_id, chunk_key)
     DO UPDATE SET
       recorded_start_at = EXCLUDED.recorded_start_at,
       recorded_end_at = EXCLUDED.recorded_end_at,
       received_at = CURRENT_TIMESTAMP,
       event_count = EXCLUDED.event_count,
       max_level = EXCLUDED.max_level,
       scopes = EXCLUDED.scopes,
       events = EXCLUDED.events,
       summary = EXCLUDED.summary,
       updated_at = CURRENT_TIMESTAMP
     RETURNING id`,
    [
      device.owner_user_id,
      device.id,
      chunkKey,
      startAt,
      endAt,
      events.length,
      maxLevel,
      scopes,
      jsonbParam(events),
      jsonbParam(summary)
    ]
  );

  await db.query(
    `UPDATE devices SET last_seen_at = CURRENT_TIMESTAMP, last_log_at = $2, updated_at = CURRENT_TIMESTAMP WHERE id = $1`,
    [device.id, endAt]
  );
  await updateCursor(device.id, "runtime_logs", chunkKey);

  return { chunkId: rows[0].id, chunkKey, eventCount: events.length, maxLevel };
};
