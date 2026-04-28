import crypto from "crypto";
import { Request } from "express";
import { Router } from "express";
import config from "../config";
import db from "../database/connection";
import { ApiError } from "../middleware/error-handler";

const router = Router();
const MAX_CHUNK_ITEMS = 30;

const LEVEL_WEIGHT: Record<string, number> = {
  debug: 0,
  info: 1,
  warn: 2,
  error: 3,
  fatal: 4
};

type JsonObject = Record<string, unknown>;

type UserRow = {
  id: string;
  external_user_key: string | null;
  display_name: string | null;
};

type DeviceRow = {
  id: string;
  owner_user_id: string;
  stable_device_key: string;
  label: string | null;
};

const isObject = (value: unknown): value is JsonObject => {
  return typeof value === "object" && value !== null && !Array.isArray(value);
};

const asObject = (value: unknown): JsonObject => {
  return isObject(value) ? value : {};
};

const asArray = (value: unknown): unknown[] => {
  return Array.isArray(value) ? value : [];
};

const cleanText = (value: unknown): string | null => {
  if (typeof value !== "string") {
    return null;
  }
  const trimmed = value.trim();
  return trimmed.length > 0 ? trimmed : null;
};

const textOr = (value: unknown, fallback: string): string => {
  return cleanText(value) ?? fallback;
};

const numberOrNull = (value: unknown): number | null => {
  if (typeof value === "number" && Number.isFinite(value)) {
    return value;
  }
  if (typeof value === "string" && value.trim()) {
    const parsed = Number(value);
    return Number.isFinite(parsed) ? parsed : null;
  }
  return null;
};

const clampKind = (value: unknown): string => {
  const normalized = cleanText(value) ?? "phone";
  return ["phone", "watch", "health_layer", "vendor_bridge", "unknown"].includes(normalized)
    ? normalized
    : "unknown";
};

const clampPlatform = (value: unknown): string => {
  const normalized = cleanText(value) ?? "unknown";
  return ["android", "ios", "web", "server", "unknown"].includes(normalized)
    ? normalized
    : "unknown";
};

const hashText = (value: string): string => {
  return crypto.createHash("sha256").update(value).digest("hex");
};

const keyPrefix = (value: string): string => {
  return value.length <= 8 ? value : value.slice(0, 8);
};

const canonicalKeyPart = (value: unknown): string => {
  return (cleanText(value) ?? "unknown").toLowerCase();
};

const deriveStableDeviceKey = (payload: JsonObject): string | null => {
  const provided = cleanText(payload.stableDeviceKey ?? payload.stable_device_key);
  if (provided) {
    return provided;
  }

  const installSeed =
    cleanText(payload.appInstallId ?? payload.app_install_id) ??
    cleanText(payload.clientDeviceId ?? payload.client_device_id) ??
    cleanText(payload.androidId ?? payload.android_id) ??
    cleanText(payload.iosVendorId ?? payload.ios_vendor_id);

  if (!installSeed) {
    return null;
  }

  const fingerprint = [
    "watch_guard_device_v1",
    canonicalKeyPart(payload.platform),
    canonicalKeyPart(payload.packageName ?? payload.package_name),
    canonicalKeyPart(payload.vendor),
    canonicalKeyPart(payload.model),
    installSeed
  ].join("|");

  return `wgdev_${hashText(fingerprint).slice(0, 32)}`;
};

const requireStableDeviceKey = (payload: JsonObject): string => {
  const key = deriveStableDeviceKey(payload);
  if (!key) {
    throw new ApiError("Provide device.stableDeviceKey, device.appInstallId or device.clientDeviceId", 400);
  }
  return key;
};

const toIso = (value: unknown, fallback?: string): string => {
  const raw = cleanText(value);
  const parsed = raw ? new Date(raw) : null;
  if (parsed && !Number.isNaN(parsed.getTime())) {
    return parsed.toISOString();
  }
  if (fallback) {
    return fallback;
  }
  return new Date().toISOString();
};

const minIso = (values: string[]): string => {
  return values.slice().sort()[0] ?? new Date().toISOString();
};

const maxIso = (values: string[]): string => {
  const sorted = values.slice().sort();
  return sorted[sorted.length - 1] ?? new Date().toISOString();
};

const chunkKeyFor = (deviceId: string, scope: string, items: JsonObject[]): string => {
  const first = cleanText(items[0]?.t) ?? cleanText(items[0]?.time) ?? "start";
  const last = cleanText(items[items.length - 1]?.t) ?? cleanText(items[items.length - 1]?.time) ?? "end";
  return hashText(`${deviceId}:${scope}:${first}:${last}:${items.length}`).slice(0, 24);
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

const requireIngestAccess = (req: Request): void => {
  if (!config.ingestKey) {
    return;
  }
  const header = req.header("X-Watch-Guard-Key") || req.header("X-Ingest-Key");
  if (header !== config.ingestKey) {
    throw new ApiError("Invalid ingest key", 401);
  }
};

const requireChunkSize = (items: unknown[], label: string): void => {
  if (items.length === 0) {
    throw new ApiError(`${label} chunk is empty`, 400);
  }
  if (items.length > MAX_CHUNK_ITEMS) {
    throw new ApiError(`${label} chunk is too large. Max ${MAX_CHUNK_ITEMS} items`, 400);
  }
};

const upsertUser = async (payload: JsonObject, fallbackStableDeviceKey: string): Promise<UserRow> => {
  const externalUserKey = textOr(
    payload.externalUserKey ?? payload.external_user_key ?? payload.id,
    `local:${fallbackStableDeviceKey}`
  );
  const displayName = cleanText(payload.displayName ?? payload.display_name) ?? "Watch Guard user";
  const rows = await db.query<UserRow>(
    `INSERT INTO users (external_user_key, display_name, first_name, last_name, phone, phone_label, email, language_code, meta)
     VALUES ($1, $2, $3, $4, $5, $6, $7, COALESCE($8, 'ru'), $9::jsonb)
     ON CONFLICT (external_user_key) WHERE external_user_key IS NOT NULL
     DO UPDATE SET
       display_name = COALESCE(EXCLUDED.display_name, users.display_name),
       first_name = COALESCE(EXCLUDED.first_name, users.first_name),
       last_name = COALESCE(EXCLUDED.last_name, users.last_name),
       phone = COALESCE(EXCLUDED.phone, users.phone),
       phone_label = COALESCE(EXCLUDED.phone_label, users.phone_label),
       email = COALESCE(EXCLUDED.email, users.email),
       language_code = COALESCE(EXCLUDED.language_code, users.language_code),
       meta = users.meta || EXCLUDED.meta,
       updated_at = CURRENT_TIMESTAMP
     RETURNING id, external_user_key, display_name`,
    [
      externalUserKey,
      displayName,
      cleanText(payload.firstName ?? payload.first_name),
      cleanText(payload.lastName ?? payload.last_name),
      cleanText(payload.phone),
      cleanText(payload.phoneLabel ?? payload.phone_label),
      cleanText(payload.email),
      cleanText(payload.languageCode ?? payload.language_code),
      asObject(payload.meta)
    ]
  );
  return rows[0];
};

const upsertDevice = async (ownerUserId: string, payload: JsonObject): Promise<DeviceRow> => {
  const stableDeviceKey = requireStableDeviceKey(payload);

  const rows = await db.query<DeviceRow>(
    `INSERT INTO devices (
       owner_user_id, device_kind, platform, stable_device_key, client_device_id, app_install_id,
       label, vendor, model, os_version, app_version, package_name,
       capabilities, permission_state, meta, last_seen_at
     ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13::jsonb, $14::jsonb, $15::jsonb, CURRENT_TIMESTAMP)
     ON CONFLICT (stable_device_key)
     DO UPDATE SET
       owner_user_id = EXCLUDED.owner_user_id,
       device_kind = EXCLUDED.device_kind,
       platform = EXCLUDED.platform,
       client_device_id = COALESCE(EXCLUDED.client_device_id, devices.client_device_id),
       app_install_id = COALESCE(EXCLUDED.app_install_id, devices.app_install_id),
       label = COALESCE(EXCLUDED.label, devices.label),
       vendor = COALESCE(EXCLUDED.vendor, devices.vendor),
       model = COALESCE(EXCLUDED.model, devices.model),
       os_version = COALESCE(EXCLUDED.os_version, devices.os_version),
       app_version = COALESCE(EXCLUDED.app_version, devices.app_version),
       package_name = COALESCE(EXCLUDED.package_name, devices.package_name),
       capabilities = devices.capabilities || EXCLUDED.capabilities,
       permission_state = devices.permission_state || EXCLUDED.permission_state,
       meta = devices.meta || EXCLUDED.meta,
       last_seen_at = CURRENT_TIMESTAMP,
       updated_at = CURRENT_TIMESTAMP
     RETURNING id, owner_user_id, stable_device_key, label`,
    [
      ownerUserId,
      clampKind(payload.deviceKind ?? payload.device_kind ?? payload.kind),
      clampPlatform(payload.platform),
      stableDeviceKey,
      cleanText(payload.clientDeviceId ?? payload.client_device_id),
      cleanText(payload.appInstallId ?? payload.app_install_id),
      cleanText(payload.label),
      cleanText(payload.vendor),
      cleanText(payload.model),
      cleanText(payload.osVersion ?? payload.os_version),
      cleanText(payload.appVersion ?? payload.app_version),
      cleanText(payload.packageName ?? payload.package_name),
      asObject(payload.capabilities),
      asObject(payload.permissionState ?? payload.permission_state),
      asObject(payload.meta)
    ]
  );
  return rows[0];
};

const storeDeviceKey = async (deviceId: string, rawKey: unknown): Promise<string | null> => {
  const value = cleanText(rawKey);
  if (!value) {
    return null;
  }
  const prefix = keyPrefix(value);
  await db.query(
    `INSERT INTO device_keys (device_id, key_type, key_prefix, key_hash, last_used_at)
     VALUES ($1, 'install', $2, $3, CURRENT_TIMESTAMP)
     ON CONFLICT (device_id, key_hash)
     DO UPDATE SET last_used_at = CURRENT_TIMESTAMP, status = 'enabled', updated_at = CURRENT_TIMESTAMP`,
    [deviceId, prefix, hashText(value)]
  );
  return prefix;
};

const resolveDevice = async (payload: JsonObject): Promise<DeviceRow> => {
  const deviceId = cleanText(payload.deviceId ?? payload.device_id);
  const stableDeviceKey = deriveStableDeviceKey(payload);
  const rows = await db.query<DeviceRow>(
    `SELECT id, owner_user_id, stable_device_key, label
     FROM devices
     WHERE ($1::text IS NOT NULL AND id = $1)
        OR ($2::text IS NOT NULL AND stable_device_key = $2)
     LIMIT 1`,
    [deviceId, stableDeviceKey]
  );
  if (!rows[0]) {
    throw new ApiError("Device is not registered", 404);
  }
  return rows[0];
};

const verifyDeviceKeyIfConfigured = async (deviceId: string, rawKey: unknown): Promise<void> => {
  const key = cleanText(rawKey);
  if (!key) {
    return;
  }
  const rows = await db.query<{ id: string }>(
    `UPDATE device_keys
     SET last_used_at = CURRENT_TIMESTAMP, updated_at = CURRENT_TIMESTAMP
     WHERE device_id = $1 AND key_hash = $2 AND status = 'enabled'
     RETURNING id`,
    [deviceId, hashText(key)]
  );
  if (!rows[0]) {
    throw new ApiError("Invalid device key", 401);
  }
};

const updateCursor = async (deviceId: string, scope: string, cursorValue: string): Promise<void> => {
  await db.query(
    `INSERT INTO sync_cursors (device_id, sync_scope, cursor_value, last_uploaded_at, last_success_at)
     VALUES ($1, $2, $3, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
     ON CONFLICT (device_id, sync_scope)
     DO UPDATE SET
       cursor_value = EXCLUDED.cursor_value,
       last_uploaded_at = CURRENT_TIMESTAMP,
       last_success_at = CURRENT_TIMESTAMP,
       last_error = NULL,
       updated_at = CURRENT_TIMESTAMP`,
    [deviceId, scope, cursorValue]
  );
};

const normalizeLocationPoint = (item: unknown): JsonObject | null => {
  const raw = asObject(item);
  const lat = numberOrNull(raw.lat ?? raw.latitude);
  const lon = numberOrNull(raw.lon ?? raw.lng ?? raw.longitude);
  if (lat == null || lon == null) {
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

const normalizeHealthSample = (item: unknown): JsonObject | null => {
  const raw = asObject(item);
  const measuredAt = toIso(raw.t ?? raw.time ?? raw.measuredAtIso ?? raw.measured_at_iso ?? raw.measuredAt);
  const sample: JsonObject = {
    t: measuredAt,
    hr: numberOrNull(raw.hr ?? raw.heartRate ?? raw.heart_rate ?? raw.pulse),
    spo2: numberOrNull(raw.spo2 ?? raw.oxygenSaturation ?? raw.oxygen_saturation),
    steps: numberOrNull(raw.steps),
    battery: numberOrNull(raw.battery ?? raw.batteryPct ?? raw.battery_pct),
    source: cleanText(raw.source ?? raw.sourceLabel ?? raw.source_label),
    pkg: cleanText(raw.packageName ?? raw.sourcePackageName ?? raw.source_package_name)
  };
  const hasValue = sample.hr != null || sample.spo2 != null || sample.steps != null || sample.battery != null;
  return hasValue ? sample : null;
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

const compactUndefined = (value: JsonObject): JsonObject => {
  return Object.fromEntries(Object.entries(value).filter(([, item]) => item !== undefined && item !== null));
};

router.use((req, _res, next) => {
  try {
    requireIngestAccess(req);
    next();
  } catch (error) {
    next(error);
  }
});

router.post("/devices/register", async (req, res, next) => {
  try {
    const body = asObject(req.body);
    const devicePayload = asObject(body.device ?? body);
    const stableDeviceKey = requireStableDeviceKey(devicePayload);

    const user = await upsertUser(asObject(body.user), stableDeviceKey);
    const device = await upsertDevice(user.id, devicePayload);
    const prefix = await storeDeviceKey(device.id, body.deviceKey ?? body.device_key);

    res.status(201).json({
      ok: true,
      user,
      device,
      keyPrefix: prefix,
      limits: { maxChunkItems: MAX_CHUNK_ITEMS },
      endpoints: {
        locationChunk: "/api/ingest/location-chunk",
        healthChunk: "/api/ingest/health-chunk",
        runtimeLogChunk: "/api/ingest/runtime-log-chunk",
        deviceSnapshot: "/api/ingest/device-snapshot"
      }
    });
  } catch (error) {
    next(error);
  }
});

router.post("/ingest/location-chunk", async (req, res, next) => {
  try {
    const body = asObject(req.body);
    const device = await resolveDevice(body);
    await verifyDeviceKeyIfConfigured(device.id, body.deviceKey ?? body.device_key);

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
         owner_user_id, device_id, chunk_key, source_adapter_id, recorded_start_at, recorded_end_at,
         point_count, first_latitude, first_longitude, last_latitude, last_longitude,
         min_accuracy_m, max_accuracy_m, bbox, path_geojson, points, meta
       ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14::jsonb, $15::jsonb, $16::jsonb, $17::jsonb)
       ON CONFLICT (device_id, chunk_key)
       DO UPDATE SET
         source_adapter_id = EXCLUDED.source_adapter_id,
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
        startAt,
        endAt,
        points.length,
        latitudes[0],
        longitudes[0],
        latitudes[latitudes.length - 1],
        longitudes[longitudes.length - 1],
        accuracies.length ? Math.min(...accuracies) : null,
        accuracies.length ? Math.max(...accuracies) : null,
        bbox,
        pathGeojson,
        points,
        asObject(body.meta)
      ]
    );

    await db.query(
      `UPDATE devices SET last_seen_at = CURRENT_TIMESTAMP, last_location_at = $2, updated_at = CURRENT_TIMESTAMP WHERE id = $1`,
      [device.id, endAt]
    );
    await updateCursor(device.id, "location", chunkKey);

    res.status(201).json({ ok: true, chunkId: rows[0].id, chunkKey, pointCount: points.length });
  } catch (error) {
    next(error);
  }
});

router.post("/ingest/health-chunk", async (req, res, next) => {
  try {
    const body = asObject(req.body);
    const device = await resolveDevice(body);
    await verifyDeviceKeyIfConfigured(device.id, body.deviceKey ?? body.device_key);

    const samples = asArray(body.samples)
      .map(normalizeHealthSample)
      .filter((item): item is JsonObject => item != null)
      .map(compactUndefined);
    requireChunkSize(samples, "health");

    const times = samples.map((sample) => String(sample.t));
    const chunkKey = textOr(body.chunkKey ?? body.chunk_key, chunkKeyFor(device.id, "health", samples));
    const startAt = toIso(body.recordedStartAt ?? body.recorded_start_at, minIso(times));
    const endAt = toIso(body.recordedEndAt ?? body.recorded_end_at, maxIso(times));
    const summary = {
      latestHeartRate: latestValue(samples, "hr"),
      latestSpo2: latestValue(samples, "spo2"),
      latestSteps: latestValue(samples, "steps"),
      latestBatteryPct: latestValue(samples, "battery"),
      heartRateCount: samples.filter((sample) => sample.hr != null).length,
      spo2Count: samples.filter((sample) => sample.spo2 != null).length,
      stepsCount: samples.filter((sample) => sample.steps != null).length
    };

    const rows = await db.query<{ id: string }>(
      `INSERT INTO health_chunks (
         owner_user_id, device_id, chunk_key, source_adapter_id, recorded_start_at, recorded_end_at,
         sample_count, samples, summary, meta
       ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8::jsonb, $9::jsonb, $10::jsonb)
       ON CONFLICT (device_id, chunk_key)
       DO UPDATE SET
         source_adapter_id = EXCLUDED.source_adapter_id,
         recorded_start_at = EXCLUDED.recorded_start_at,
         recorded_end_at = EXCLUDED.recorded_end_at,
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
        textOr(body.sourceAdapterId ?? body.source_adapter_id, "health_connect"),
        startAt,
        endAt,
        samples.length,
        samples,
        summary,
        asObject(body.meta)
      ]
    );

    await db.query(
      `UPDATE devices SET last_seen_at = CURRENT_TIMESTAMP, last_health_at = $2, updated_at = CURRENT_TIMESTAMP WHERE id = $1`,
      [device.id, endAt]
    );
    await updateCursor(device.id, "health", chunkKey);

    res.status(201).json({ ok: true, chunkId: rows[0].id, chunkKey, sampleCount: samples.length, summary });
  } catch (error) {
    next(error);
  }
});

router.post("/ingest/runtime-log-chunk", async (req, res, next) => {
  try {
    const body = asObject(req.body);
    const device = await resolveDevice(body);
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
      return LEVEL_WEIGHT[nextLevel] > LEVEL_WEIGHT[current] ? nextLevel : current;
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
      [device.owner_user_id, device.id, chunkKey, startAt, endAt, events.length, maxLevel, scopes, events, summary]
    );

    await db.query(
      `UPDATE devices SET last_seen_at = CURRENT_TIMESTAMP, last_log_at = $2, updated_at = CURRENT_TIMESTAMP WHERE id = $1`,
      [device.id, endAt]
    );
    await updateCursor(device.id, "runtime_logs", chunkKey);

    res.status(201).json({ ok: true, chunkId: rows[0].id, chunkKey, eventCount: events.length, maxLevel });
  } catch (error) {
    next(error);
  }
});

router.post("/ingest/device-snapshot", async (req, res, next) => {
  try {
    const body = asObject(req.body);
    const device = await resolveDevice(body);
    await verifyDeviceKeyIfConfigured(device.id, body.deviceKey ?? body.device_key);

    const recordedAt = toIso(body.recordedAt ?? body.recorded_at ?? body.recordedAtIso ?? body.recorded_at_iso);
    const snapshotKey = textOr(body.snapshotKey ?? body.snapshot_key, hashText(`${device.id}:snapshot:${recordedAt}`).slice(0, 24));
    const permissionState = asObject(body.permissionState ?? body.permission_state);
    const healthConnectState = asObject(body.healthConnectState ?? body.health_connect_state);
    const locationState = asObject(body.locationState ?? body.location_state);

    const rows = await db.query<{ id: string }>(
      `INSERT INTO device_snapshots (
         owner_user_id, device_id, snapshot_key, recorded_at, runtime_state, permission_state,
         health_connect_state, location_state, app_state, raw
       ) VALUES ($1, $2, $3, $4, $5::jsonb, $6::jsonb, $7::jsonb, $8::jsonb, $9::jsonb, $10::jsonb)
       ON CONFLICT (device_id, snapshot_key)
       DO UPDATE SET
         recorded_at = EXCLUDED.recorded_at,
         runtime_state = EXCLUDED.runtime_state,
         permission_state = EXCLUDED.permission_state,
         health_connect_state = EXCLUDED.health_connect_state,
         location_state = EXCLUDED.location_state,
         app_state = EXCLUDED.app_state,
         raw = EXCLUDED.raw,
         updated_at = CURRENT_TIMESTAMP
       RETURNING id`,
      [
        device.owner_user_id,
        device.id,
        snapshotKey,
        recordedAt,
        asObject(body.runtimeState ?? body.runtime_state),
        permissionState,
        healthConnectState,
        locationState,
        asObject(body.appState ?? body.app_state),
        asObject(body.raw)
      ]
    );

    await db.query(
      `UPDATE devices
       SET last_seen_at = CURRENT_TIMESTAMP,
           permission_state = permission_state || $2::jsonb,
           meta = meta || $3::jsonb,
           updated_at = CURRENT_TIMESTAMP
       WHERE id = $1`,
      [device.id, permissionState, asObject(body.deviceMeta ?? body.device_meta)]
    );
    await updateCursor(device.id, "device_state", snapshotKey);

    res.status(201).json({ ok: true, snapshotId: rows[0].id, snapshotKey });
  } catch (error) {
    next(error);
  }
});

router.get("/map/devices", async (req, res, next) => {
  try {
    const limit = Math.min(Number(req.query.limit || 100) || 100, 500);
    const rows = await db.query(
      `SELECT * FROM device_map_latest
       ORDER BY COALESCE(latest_location_at, last_seen_at, updated_at) DESC
       LIMIT $1`,
      [limit]
    );
    res.json({ ok: true, data: rows });
  } catch (error) {
    next(error);
  }
});

router.get("/map/devices/:deviceId/location-chunks", async (req, res, next) => {
  try {
    const limit = Math.min(Number(req.query.limit || 50) || 50, 200);
    const rows = await db.query(
      `SELECT id, chunk_key, recorded_start_at, recorded_end_at, point_count, bbox, path_geojson, points, meta, updated_at
       FROM location_chunks
       WHERE device_id = $1 OR owner_user_id = $1
       ORDER BY recorded_end_at DESC
       LIMIT $2`,
      [req.params.deviceId, limit]
    );
    res.json({ ok: true, data: rows });
  } catch (error) {
    next(error);
  }
});

router.get("/diagnostics/devices", async (req, res, next) => {
  try {
    const limit = Math.min(Number(req.query.limit || 100) || 100, 500);
    const rows = await db.query(
      `SELECT * FROM device_diagnostics_latest
       ORDER BY COALESCE(latest_snapshot_at, latest_log_at, last_seen_at, updated_at) DESC
       LIMIT $1`,
      [limit]
    );
    res.json({ ok: true, data: rows });
  } catch (error) {
    next(error);
  }
});

router.get("/diagnostics/devices/:deviceId", async (req, res, next) => {
  try {
    const deviceRows = await db.query(
      `SELECT * FROM device_diagnostics_latest WHERE device_id = $1 LIMIT 1`,
      [req.params.deviceId]
    );
    if (!deviceRows[0]) {
      throw new ApiError("Device not found", 404);
    }
    const [snapshots, healthChunks, logChunks, locationChunks] = await Promise.all([
      db.query(
        `SELECT * FROM device_snapshots WHERE device_id = $1 ORDER BY recorded_at DESC LIMIT 10`,
        [req.params.deviceId]
      ),
      db.query(
        `SELECT * FROM health_chunks WHERE device_id = $1 ORDER BY recorded_end_at DESC LIMIT 20`,
        [req.params.deviceId]
      ),
      db.query(
        `SELECT * FROM runtime_log_chunks WHERE device_id = $1 ORDER BY recorded_end_at DESC LIMIT 20`,
        [req.params.deviceId]
      ),
      db.query(
        `SELECT id, chunk_key, recorded_start_at, recorded_end_at, point_count, bbox, path_geojson, points, meta
         FROM location_chunks WHERE device_id = $1 ORDER BY recorded_end_at DESC LIMIT 20`,
        [req.params.deviceId]
      )
    ]);
    res.json({
      ok: true,
      device: deviceRows[0],
      snapshots,
      healthChunks,
      logChunks,
      locationChunks
    });
  } catch (error) {
    next(error);
  }
});

export default router;
