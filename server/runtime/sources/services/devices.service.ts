import db from "../database/connection";
import { ApiError, safeDbTransaction } from "../middleware/error-handler";
import { deriveStableDeviceKey, hashText, keyPrefix } from "../utils/ids";
import {
  devicePolicyFromMeta,
  MobileRuntimePolicy,
  normalizeMobileRuntimePolicy
} from "./mobile-policy.service";
import {
  asObject,
  cleanText,
  clampDeviceKind,
  clampPlatform,
  jsonbParam,
  JsonObject,
  numberOrNull,
  textOr
} from "../utils/json";

export const MAX_CHUNK_ITEMS = 30;

export type UserRow = {
  id: string;
  external_user_key: string | null;
  display_name: string | null;
};

export type DeviceRow = {
  id: string;
  owner_user_id: string;
  stable_device_key: string;
  label: string | null;
};

export type AdminDeviceDataScope = "single" | "linked" | "owner";

export type AdminDeviceScopeResult = {
  scope: AdminDeviceDataScope;
  baseDevice: JsonObject;
  devices: JsonObject[];
  deviceIds: string[];
};

type QueryRunner = {
  query: <T = any>(sql: string, params?: unknown[]) => Promise<T[]>;
};

const requireStableDeviceKey = (payload: JsonObject): string => {
  const key = deriveStableDeviceKey(payload);
  if (!key) {
    throw new ApiError("Provide device.appInstallId, device.clientDeviceId or device.stableDeviceKey", 400);
  }
  return key;
};

const optionalDeviceKind = (payload: JsonObject): string | null => {
  if (payload.deviceKind == null && payload.device_kind == null && payload.kind == null) {
    return null;
  }
  return clampDeviceKind(payload.deviceKind ?? payload.device_kind ?? payload.kind);
};

const optionalPlatform = (payload: JsonObject): string | null => {
  if (payload.platform == null) {
    return null;
  }
  return clampPlatform(payload.platform);
};

const normalizeAdminDeviceDataScope = (value: unknown): AdminDeviceDataScope => {
  const normalized = cleanText(value)?.toLowerCase();
  if (normalized === "owner" || normalized === "linked" || normalized === "single") {
    return normalized;
  }
  return "single";
};

const lowerText = (value: unknown): string => cleanText(value)?.toLowerCase() ?? "";

const resolveCanonicalDevice = async (
  query: QueryRunner,
  deviceIdOrStableKey: string
): Promise<JsonObject | null> => {
  const rows = await query.query<JsonObject>(
    `SELECT *
     FROM devices
     WHERE id = $1 OR stable_device_key = $1
     LIMIT 1`,
    [deviceIdOrStableKey]
  );
  const device = rows[0];
  if (!device) {
    return null;
  }

  const appInstallId = cleanText(device.app_install_id);
  if (!appInstallId) {
    return device;
  }

  const canonicalRows = await query.query<JsonObject>(
    `SELECT *
     FROM devices
     WHERE app_install_id = $1
     ORDER BY created_at ASC
     LIMIT 1`,
    [appInstallId]
  );
  return canonicalRows[0] ?? device;
};

export const resolveAdminDeviceScope = async (
  deviceId: string,
  scopeValue: unknown
): Promise<AdminDeviceScopeResult> => {
  const scope = normalizeAdminDeviceDataScope(scopeValue);
  const baseRows = await db.query<JsonObject>(
    `SELECT *
     FROM devices
     WHERE id = $1 OR stable_device_key = $1
     LIMIT 1`,
    [deviceId]
  );
  const baseDevice = baseRows[0];
  if (!baseDevice) {
    throw new ApiError("Device not found", 404);
  }

  if (scope === "single") {
    return {
      scope,
      baseDevice,
      devices: [baseDevice],
      deviceIds: [String(baseDevice.id)]
    };
  }

  if (scope === "owner") {
    const rows = await db.query<JsonObject>(
      `SELECT *
       FROM devices
       WHERE owner_user_id = $1
       ORDER BY COALESCE(last_seen_at, updated_at, created_at) DESC`,
      [baseDevice.owner_user_id]
    );
    return {
      scope,
      baseDevice,
      devices: rows,
      deviceIds: rows.map((row) => String(row.id))
    };
  }

  const platform = cleanText(baseDevice.platform);
  const vendor = lowerText(baseDevice.vendor);
  const model = lowerText(baseDevice.model);
  const deviceKind = cleanText(baseDevice.device_kind) ?? "phone";
  if (!platform || !vendor || !model) {
    return {
      scope,
      baseDevice,
      devices: [baseDevice],
      deviceIds: [String(baseDevice.id)]
    };
  }

  const ownerRows = await db.query<JsonObject>(
    `SELECT *
     FROM devices
     WHERE owner_user_id = $1
       AND platform = $2
       AND LOWER(COALESCE(vendor, '')) = $3
       AND LOWER(COALESCE(model, '')) = $4
       AND device_kind = $5
     ORDER BY COALESCE(last_seen_at, updated_at, created_at) DESC`,
    [baseDevice.owner_user_id, platform, vendor, model, deviceKind]
  );
  const rows = ownerRows.length > 1
    ? ownerRows
    : await db.query<JsonObject>(
        `SELECT *
         FROM devices
         WHERE platform = $1
           AND LOWER(COALESCE(vendor, '')) = $2
           AND LOWER(COALESCE(model, '')) = $3
           AND device_kind = $4
         ORDER BY COALESCE(last_seen_at, updated_at, created_at) DESC
         LIMIT 50`,
        [platform, vendor, model, deviceKind]
      );

  return {
    scope,
    baseDevice,
    devices: rows.length ? rows : [baseDevice],
    deviceIds: (rows.length ? rows : [baseDevice]).map((row) => String(row.id))
  };
};

export const upsertUser = async (payload: JsonObject, fallbackStableDeviceKey: string): Promise<UserRow> => {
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
      jsonbParam(asObject(payload.meta))
    ]
  );
  return rows[0];
};

export const upsertDevice = async (ownerUserId: string, payload: JsonObject): Promise<DeviceRow> => {
  const stableDeviceKey = requireStableDeviceKey(payload);
  const appInstallId = cleanText(payload.appInstallId ?? payload.app_install_id);
  const clientDeviceId = cleanText(payload.clientDeviceId ?? payload.client_device_id);

  return safeDbTransaction(async (tx) => {
    const lockKey = appInstallId || stableDeviceKey;
    await tx.query("SELECT pg_advisory_xact_lock(hashtext($1)::bigint)", [`device:${lockKey}`]);

    const values = [
      ownerUserId,
      clampDeviceKind(payload.deviceKind ?? payload.device_kind ?? payload.kind),
      clampPlatform(payload.platform),
      stableDeviceKey,
      clientDeviceId,
      appInstallId,
      cleanText(payload.label),
      cleanText(payload.vendor),
      cleanText(payload.model),
      cleanText(payload.osVersion ?? payload.os_version),
      cleanText(payload.appVersion ?? payload.app_version),
      cleanText(payload.packageName ?? payload.package_name),
      jsonbParam(asObject(payload.capabilities)),
      jsonbParam(asObject(payload.permissionState ?? payload.permission_state)),
      jsonbParam(asObject(payload.meta))
    ];

    if (appInstallId) {
      const existingRows = await tx.query<DeviceRow>(
        `UPDATE devices
         SET owner_user_id = $1,
             device_kind = $2,
             platform = $3,
             client_device_id = COALESCE($5, client_device_id),
             app_install_id = COALESCE($6, app_install_id),
             label = COALESCE($7, label),
             vendor = COALESCE($8, vendor),
             model = COALESCE($9, model),
             os_version = COALESCE($10, os_version),
             app_version = COALESCE($11, app_version),
             package_name = COALESCE($12, package_name),
             capabilities = capabilities || $13::jsonb,
             permission_state = permission_state || $14::jsonb,
             meta = meta || $15::jsonb,
             last_seen_at = CURRENT_TIMESTAMP,
             updated_at = CURRENT_TIMESTAMP
         WHERE id = (
           SELECT id
           FROM devices
           WHERE app_install_id = $6
              OR stable_device_key = $4
           ORDER BY created_at ASC
           LIMIT 1
         )
         RETURNING id, owner_user_id, stable_device_key, label`,
        values
      );
      if (existingRows[0]) {
        return existingRows[0];
      }
    }

    const rows = await tx.query<DeviceRow>(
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
      values
    );
    return rows[0];
  }, "upsert device");
};

export const storeDeviceKey = async (deviceId: string, rawKey: unknown): Promise<string | null> => {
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

export const registerDevice = async (payload: JsonObject): Promise<{
  user: UserRow;
  device: DeviceRow;
  keyPrefix: string | null;
  limits: { maxChunkItems: number };
}> => {
  const devicePayload = asObject(payload.device ?? payload);
  const stableDeviceKey = requireStableDeviceKey(devicePayload);
  const user = await upsertUser(asObject(payload.user), stableDeviceKey);
  const device = await upsertDevice(user.id, devicePayload);
  const prefix = await storeDeviceKey(device.id, payload.deviceKey ?? payload.device_key);

  return {
    user,
    device,
    keyPrefix: prefix,
    limits: { maxChunkItems: MAX_CHUNK_ITEMS }
  };
};

export const resolveDevice = async (payload: JsonObject): Promise<DeviceRow> => {
  const deviceId = cleanText(payload.deviceId ?? payload.device_id);
  const stableDeviceKey = deriveStableDeviceKey(payload);
  const device = deviceId
    ? await resolveCanonicalDevice(db, deviceId)
    : stableDeviceKey
      ? await resolveCanonicalDevice(db, stableDeviceKey)
      : null;
  if (!device) {
    throw new ApiError("Device is not registered", 404);
  }
  return {
    id: String(device.id),
    owner_user_id: String(device.owner_user_id),
    stable_device_key: String(device.stable_device_key),
    label: cleanText(device.label)
  };
};

export const verifyDeviceKeyIfConfigured = async (deviceId: string, rawKey: unknown): Promise<void> => {
  const key = cleanText(rawKey);
  if (!key) {
    const rows = await db.query<{ count: number }>(
      `SELECT COUNT(*)::int AS count
       FROM device_keys
       WHERE device_id = $1 AND status = 'enabled'`,
      [deviceId]
    );
    if (Number(rows[0]?.count || 0) > 0) {
      throw new ApiError("Device key is required", 401);
    }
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

export const getDeviceBootstrap = async (deviceId: string): Promise<JsonObject> => {
  const canonical = await resolveCanonicalDevice(db, deviceId);
  if (!canonical) {
    throw new ApiError("Device not found", 404);
  }

  const devices = await db.query(
    `SELECT d.*, u.external_user_key, u.display_name
     FROM devices d
     JOIN users u ON u.id = d.owner_user_id
     WHERE d.id = $1
     LIMIT 1`,
    [canonical.id]
  );
  const device = devices[0];
  if (!device) {
    throw new ApiError("Device not found", 404);
  }

  const [cursors, latestSnapshot, latestLocationChunk, latestHealthChunk, latestRuntimeLogChunk] = await Promise.all([
    db.query(
      `SELECT sync_scope, cursor_value, pending_count, last_uploaded_at, last_success_at, last_error, meta, updated_at
       FROM sync_cursors
       WHERE device_id = $1
       ORDER BY sync_scope ASC`,
      [device.id]
    ),
    db.query(
      `SELECT id, snapshot_key, recorded_at, runtime_state, permission_state, health_connect_state, location_state, app_state
       FROM device_snapshots
       WHERE device_id = $1
       ORDER BY recorded_at DESC
       LIMIT 1`,
      [device.id]
    ),
    db.query(
      `SELECT id, chunk_key, recorded_end_at, point_count
       FROM location_chunks
       WHERE device_id = $1
       ORDER BY recorded_end_at DESC
       LIMIT 1`,
      [device.id]
    ),
    db.query(
      `SELECT id, chunk_key, recorded_end_at, sample_count, summary
       FROM health_chunks
       WHERE device_id = $1
       ORDER BY recorded_end_at DESC
       LIMIT 1`,
      [device.id]
    ),
    db.query(
      `SELECT id, chunk_key, recorded_end_at, event_count, max_level, summary
       FROM runtime_log_chunks
       WHERE device_id = $1
       ORDER BY recorded_end_at DESC
       LIMIT 1`,
      [device.id]
    )
  ]);

  return {
    device,
    policy: devicePolicyFromMeta(device),
    cursors,
    latest: {
      snapshot: latestSnapshot[0] ?? null,
      locationChunk: latestLocationChunk[0] ?? null,
      healthChunk: latestHealthChunk[0] ?? null,
      runtimeLogChunk: latestRuntimeLogChunk[0] ?? null
    },
    limits: { maxChunkItems: MAX_CHUNK_ITEMS }
  };
};

export const getDeviceRuntimePolicy = async (deviceId: string): Promise<MobileRuntimePolicy> => {
  const device = await resolveCanonicalDevice(db, deviceId);
  if (!device) {
    throw new ApiError("Device not found", 404);
  }
  return devicePolicyFromMeta(device);
};

export const updateDeviceRuntimePolicy = async (
  deviceId: string,
  payload: JsonObject
): Promise<MobileRuntimePolicy> => {
  const policyPayload = asObject(payload.policy ?? payload);
  const device = await resolveCanonicalDevice(db, deviceId);
  if (!device) {
    throw new ApiError("Device not found", 404);
  }

  const currentPolicy = devicePolicyFromMeta(device);
  const requestedPolicy = normalizeMobileRuntimePolicy(
    {
      ...policyPayload,
      revision:
        cleanText(policyPayload.revision) ??
        `device-policy-${new Date().toISOString()}`
    },
    currentPolicy
  );

  const rows = await db.query<JsonObject>(
    `UPDATE devices
     SET meta = COALESCE(meta, '{}'::jsonb) || $2::jsonb,
         updated_at = CURRENT_TIMESTAMP
     WHERE id = $1
     RETURNING *`,
    [
      device.id,
      jsonbParam({
        runtimePolicy: requestedPolicy
      })
    ]
  );

  return devicePolicyFromMeta(rows[0]);
};

export const updateDeviceState = async (deviceId: string, payload: JsonObject): Promise<JsonObject> => {
  const body = asObject(payload.device ?? payload);
  const status = cleanText(body.status);
  const canonical = await resolveCanonicalDevice(db, deviceId);
  if (!canonical) {
    throw new ApiError("Device not found", 404);
  }
  const rows = await db.query<JsonObject>(
    `UPDATE devices
     SET
       device_kind = COALESCE($2, device_kind),
       platform = COALESCE($3, platform),
       label = COALESCE($4, label),
       vendor = COALESCE($5, vendor),
       model = COALESCE($6, model),
       os_version = COALESCE($7, os_version),
       app_version = COALESCE($8, app_version),
       package_name = COALESCE($9, package_name),
       status = COALESCE($10, status),
       capabilities = capabilities || $11::jsonb,
       permission_state = permission_state || $12::jsonb,
       meta = meta || $13::jsonb,
       last_seen_at = CURRENT_TIMESTAMP,
       updated_at = CURRENT_TIMESTAMP
     WHERE id = $1
     RETURNING *`,
    [
      canonical.id,
      optionalDeviceKind(body),
      optionalPlatform(body),
      cleanText(body.label),
      cleanText(body.vendor),
      cleanText(body.model),
      cleanText(body.osVersion ?? body.os_version),
      cleanText(body.appVersion ?? body.app_version),
      cleanText(body.packageName ?? body.package_name),
      status && ["enabled", "disabled", "lost", "debug"].includes(status) ? status : null,
      jsonbParam(asObject(body.capabilities)),
      jsonbParam(asObject(body.permissionState ?? body.permission_state)),
      jsonbParam(asObject(body.meta ?? body.deviceMeta ?? body.device_meta))
    ]
  );
  if (!rows[0]) {
    throw new ApiError("Device not found", 404);
  }
  return rows[0];
};

export const listMapDevices = async (limitValue: unknown): Promise<unknown[]> => {
  const limit = Math.min(numberOrNull(limitValue) ?? 100, 500);
  return db.query(
    `SELECT * FROM device_map_latest
     ORDER BY COALESCE(latest_location_at, last_seen_at, updated_at) DESC
     LIMIT $1`,
    [limit]
  );
};

export const listMapLocationChunks = async (deviceId: string, limitValue: unknown): Promise<unknown[]> => {
  const limit = Math.min(numberOrNull(limitValue) ?? 50, 200);
  return db.query(
    `SELECT id, chunk_key, recorded_start_at, recorded_end_at, point_count, bbox, path_geojson, points, meta, updated_at
     FROM location_chunks
     WHERE device_id = $1 OR owner_user_id = $1
     ORDER BY recorded_end_at DESC
     LIMIT $2`,
    [deviceId, limit]
  );
};

export const listDiagnosticsDevices = async (limitValue: unknown): Promise<unknown[]> => {
  const limit = Math.min(numberOrNull(limitValue) ?? 100, 500);
  return db.query(
    `SELECT * FROM device_diagnostics_latest
     ORDER BY COALESCE(latest_snapshot_at, latest_log_at, last_seen_at, updated_at) DESC
     LIMIT $1`,
    [limit]
  );
};

export const getDeviceDiagnostics = async (deviceId: string): Promise<JsonObject> => {
  const deviceRows = await db.query(
    `SELECT * FROM device_diagnostics_latest WHERE device_id = $1 LIMIT 1`,
    [deviceId]
  );
  if (!deviceRows[0]) {
    throw new ApiError("Device not found", 404);
  }

  const [snapshots, healthChunks, logChunks, locationChunks] = await Promise.all([
    db.query(
      `SELECT * FROM device_snapshots WHERE device_id = $1 ORDER BY recorded_at DESC LIMIT 10`,
      [deviceId]
    ),
    db.query(
      `SELECT * FROM health_chunks WHERE device_id = $1 ORDER BY recorded_end_at DESC LIMIT 20`,
      [deviceId]
    ),
    db.query(
      `SELECT * FROM runtime_log_chunks WHERE device_id = $1 ORDER BY recorded_end_at DESC LIMIT 20`,
      [deviceId]
    ),
    db.query(
      `SELECT id, chunk_key, recorded_start_at, recorded_end_at, point_count, bbox, path_geojson, points, meta
       FROM location_chunks WHERE device_id = $1 ORDER BY recorded_end_at DESC LIMIT 20`,
      [deviceId]
    )
  ]);

  return {
    device: deviceRows[0],
    snapshots,
    healthChunks,
    logChunks,
    locationChunks
  };
};
