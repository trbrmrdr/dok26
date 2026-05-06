import db from "../database/connection";
import { ApiError } from "../middleware/error-handler";
import { DeviceRow, MAX_CHUNK_ITEMS, resolveDevice, verifyDeviceKeyIfConfigured } from "./devices.service";
import { updateCursor } from "./sync-cursors.service";
import { sourceAppIdentityFromPayload } from "./source-app-identity";
import { chunkKeyFor } from "../utils/ids";
import { asArray, asObject, cleanText, compactUndefined, jsonbParam, JsonObject, numberOrNull, textOr } from "../utils/json";
import { maxIso, minIso, toIso, toOptionalIso } from "../utils/time";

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

const firstPresent = (...values: unknown[]): unknown => {
  return values.find((value) => {
    if (value == null) {
      return false;
    }
    return typeof value !== "string" || value.trim().length > 0;
  });
};

const normalizeTags = (...values: unknown[]): string[] => {
  const tags = values.flatMap((value) => {
    if (Array.isArray(value)) {
      return value;
    }
    if (typeof value === "string") {
      return value.split(",");
    }
    return [];
  });

  return [...new Set(
    tags
      .map((tag) => cleanText(tag))
      .filter((tag): tag is string => tag != null)
      .map((tag) => tag.toLowerCase())
  )];
};

const textField = (
  raw: JsonObject,
  context: JsonObject,
  ...keys: string[]
): string | undefined => {
  for (const key of keys) {
    const value = cleanText(firstPresent(raw[key], context[key]));
    if (value) {
      return value;
    }
  }
  return undefined;
};

const numberField = (
  raw: JsonObject,
  context: JsonObject,
  ...keys: string[]
): number | undefined => {
  for (const key of keys) {
    const value = numberOrNull(firstPresent(raw[key], context[key]));
    if (value != null) {
      return value;
    }
  }
  return undefined;
};

const optionalRawField = (
  raw: JsonObject,
  context: JsonObject,
  ...keys: string[]
): unknown => {
  for (const key of keys) {
    const value = firstPresent(raw[key], context[key]);
    if (value != null && value !== "") {
      return value;
    }
  }
  return undefined;
};

const isoField = (
  raw: JsonObject,
  context: JsonObject,
  ...keys: string[]
): string | undefined => {
  for (const key of keys) {
    const value = cleanText(firstPresent(raw[key], context[key]));
    if (!value) {
      continue;
    }
    const parsed = new Date(value);
    if (!Number.isNaN(parsed.getTime())) {
      return parsed.toISOString();
    }
  }
  return undefined;
};

const normalizeLogEvent = (item: unknown): JsonObject | null => {
  if (typeof item === "string") {
    const message = cleanText(item);
    return message
      ? {
          t: new Date().toISOString(),
          level: "info",
          scope: "runtime",
          message,
          context: {}
        }
      : null;
  }

  const raw = asObject(item);
  if (Object.keys(raw).length === 0) {
    return null;
  }

  const context = {
    ...asObject(raw.extra),
    ...asObject(raw.context)
  };
  const rawError = asObject(raw.error);
  const contextError = asObject(context.error);
  const message =
    cleanText(
      firstPresent(
        raw.message,
        raw.msg,
        raw.text,
        context.message,
        context.msg,
        context.text,
        raw.errorMessage,
        raw.error_message,
        raw.error,
        context.error,
        rawError.message,
        contextError.message,
        raw.operation,
        context.operation
      )
    ) ?? "Runtime event";
  if (!message) {
    return null;
  }
  const level = (textField(raw, context, "level") ?? "info").toLowerCase();
  const scope = (textField(raw, context, "scope") ?? "runtime").toLowerCase();
  const tags = normalizeTags(raw.tags, raw.tag, context.tags, context.tag);
  const eventId = textField(raw, context, "eventId", "event_id");
  return {
    eventId,
    t: toIso(raw.t ?? raw.time ?? raw.recordedAtIso ?? raw.recorded_at_iso ?? raw.recordedAt),
    level: LEVEL_WEIGHT[level] == null ? "info" : level,
    scope,
    message,
    tags: tags.length ? tags : undefined,
    operation: textField(raw, context, "operation"),
    stage: textField(raw, context, "stage"),
    result: textField(raw, context, "result"),
    durationMs: numberField(raw, context, "durationMs", "duration_ms"),
    adapterId: textField(raw, context, "adapterId", "adapter_id", "sourceAdapterId", "source_adapter_id"),
    sourcePackageName: textField(
      raw,
      context,
      "sourcePackageName",
      "source_package_name",
      "packageName",
      "package_name"
    ),
    sentAtIso: isoField(raw, context, "sentAtIso", "sent_at_iso", "sentAt", "sent_at"),
    measuredAtIso: isoField(raw, context, "measuredAtIso", "measured_at_iso", "measuredAt", "measured_at"),
    receivedAtIso: isoField(raw, context, "receivedAtIso", "received_at_iso", "receivedAt", "received_at"),
    localRecordId: textField(raw, context, "localRecordId", "local_record_id", "recordId", "record_id") ?? eventId,
    chunkKey: textField(raw, context, "chunkKey", "chunk_key"),
    snapshotKey: textField(raw, context, "snapshotKey", "snapshot_key"),
    error: optionalRawField(raw, context, "error"),
    stackTrace: textField(raw, context, "stackTrace", "stack_trace"),
    context
  };
};

const collectEventTexts = (events: JsonObject[], key: string): string[] => {
  return [...new Set(
    events
      .map((event) => cleanText(event[key] ?? asObject(event.context)[key]))
      .filter((value): value is string => value != null)
  )];
};

const collectEventTags = (events: JsonObject[]): string[] => {
  return [...new Set(
    events.flatMap((event) =>
      normalizeTags(event.tags, asObject(event.context).tags)
    )
  )];
};

export const storeRuntimeLogChunk = async (payload: JsonObject): Promise<JsonObject> => {
  const body = asObject(payload);
  const device: DeviceRow = await resolveDevice(body);
  await verifyDeviceKeyIfConfigured(device.id, body.deviceKey ?? body.device_key);
  const sourceApp = sourceAppIdentityFromPayload(body);

  const events = asArray(body.events)
    .map(normalizeLogEvent)
    .filter((item): item is JsonObject => item != null)
    .map(compactUndefined);
  requireChunkSize(events, "runtime log");

  const times = events.map((event) => String(event.t));
  const chunkKey = textOr(body.chunkKey ?? body.chunk_key, chunkKeyFor(device.id, "runtime_logs", events));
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
  const levels = events.map((event) => String(event.level));
  const maxLevel = levels.reduce((current, nextLevel) => {
    return (LEVEL_WEIGHT[nextLevel] ?? 1) > (LEVEL_WEIGHT[current] ?? 1) ? nextLevel : current;
  }, "info");
  const scopes = [...new Set(events.map((event) => String(event.scope)))];
  const tags = collectEventTags(events);
  const summary = {
    firstMessage: events[0]?.message ?? null,
    lastMessage: events[events.length - 1]?.message ?? null,
    errorCount: events.filter((event) => ["error", "fatal"].includes(String(event.level))).length,
    warnCount: events.filter((event) => String(event.level) === "warn").length,
    scopes,
    tags,
    operations: collectEventTexts(events, "operation"),
    firstEventAt: startAt,
    lastEventAt: endAt
  };

  const rows = await db.query<{ id: string }>(
    `INSERT INTO runtime_log_chunks (
       owner_user_id, device_id, chunk_key, source_app_version, source_package_name, recorded_start_at, recorded_end_at, client_sent_at,
       event_count, max_level, scopes, events, summary
     ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11::text[], $12::jsonb, $13::jsonb)
     ON CONFLICT (device_id, chunk_key)
     DO UPDATE SET
       source_app_version = EXCLUDED.source_app_version,
       source_package_name = EXCLUDED.source_package_name,
       recorded_start_at = EXCLUDED.recorded_start_at,
       recorded_end_at = EXCLUDED.recorded_end_at,
       client_sent_at = EXCLUDED.client_sent_at,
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
      sourceApp.sourceAppVersion,
      sourceApp.sourcePackageName,
      startAt,
      endAt,
      clientSentAt,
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
