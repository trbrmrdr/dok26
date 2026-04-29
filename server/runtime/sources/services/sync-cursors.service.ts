import db from "../database/connection";
import { ApiError } from "../middleware/error-handler";
import { asObject, cleanText, jsonbParam, JsonObject, numberOrNull } from "../utils/json";

const SYNC_SCOPES = ["location", "health", "runtime_logs", "device_state", "alerts"] as const;

export type SyncScope = (typeof SYNC_SCOPES)[number];

const normalizeScope = (value: unknown): SyncScope => {
  const scope = cleanText(value) as SyncScope | null;
  if (!scope || !SYNC_SCOPES.includes(scope)) {
    throw new ApiError("Invalid sync scope", 400);
  }
  return scope;
};

export const updateCursor = async (deviceId: string, scope: SyncScope, cursorValue: string): Promise<void> => {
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

export const getSyncCursors = async (deviceId: string): Promise<JsonObject> => {
  const devices = await db.query<{ id: string }>(
    `SELECT id FROM devices WHERE id = $1 OR stable_device_key = $1 LIMIT 1`,
    [deviceId]
  );
  const device = devices[0];
  if (!device) {
    throw new ApiError("Device not found", 404);
  }

  const rows = await db.query(
    `SELECT sync_scope, cursor_value, pending_count, last_uploaded_at, last_success_at, last_error, meta, updated_at
     FROM sync_cursors
     WHERE device_id = $1
     ORDER BY sync_scope ASC`,
    [device.id]
  );
  const byScope = Object.fromEntries(rows.map((row: any) => [row.sync_scope, row]));

  return {
    deviceId: device.id,
    cursors: {
      location: byScope.location ?? null,
      health: byScope.health ?? null,
      runtime_logs: byScope.runtime_logs ?? null,
      device_state: byScope.device_state ?? null
    }
  };
};

export const acknowledgeSync = async (payload: JsonObject): Promise<JsonObject> => {
  const body = asObject(payload);
  const deviceId = cleanText(body.deviceId ?? body.device_id);
  if (!deviceId) {
    throw new ApiError("deviceId is required", 400);
  }

  const devices = await db.query<{ id: string }>(
    `SELECT id FROM devices WHERE id = $1 OR stable_device_key = $1 LIMIT 1`,
    [deviceId]
  );
  const device = devices[0];
  if (!device) {
    throw new ApiError("Device not found", 404);
  }

  const scope = normalizeScope(body.syncScope ?? body.sync_scope ?? body.scope);
  const cursorValue = cleanText(body.cursorValue ?? body.cursor_value ?? body.cursor ?? body.chunkKey ?? body.chunk_key);
  const pendingCount = Math.max(0, numberOrNull(body.pendingCount ?? body.pending_count) ?? 0);
  const lastError = cleanText(body.lastError ?? body.last_error);

  const rows = await db.query<JsonObject>(
    `INSERT INTO sync_cursors (
       device_id, sync_scope, cursor_value, pending_count, last_uploaded_at, last_success_at, last_error, meta
     ) VALUES ($1, $2, $3, $4, CURRENT_TIMESTAMP, CASE WHEN $5::text IS NULL THEN CURRENT_TIMESTAMP ELSE NULL END, $5, $6::jsonb)
     ON CONFLICT (device_id, sync_scope)
     DO UPDATE SET
       cursor_value = COALESCE(EXCLUDED.cursor_value, sync_cursors.cursor_value),
       pending_count = EXCLUDED.pending_count,
       last_uploaded_at = CURRENT_TIMESTAMP,
       last_success_at = CASE WHEN EXCLUDED.last_error IS NULL THEN CURRENT_TIMESTAMP ELSE sync_cursors.last_success_at END,
       last_error = EXCLUDED.last_error,
       meta = sync_cursors.meta || EXCLUDED.meta,
       updated_at = CURRENT_TIMESTAMP
     RETURNING *`,
    [device.id, scope, cursorValue, pendingCount, lastError, jsonbParam(asObject(body.meta))]
  );

  return rows[0];
};
