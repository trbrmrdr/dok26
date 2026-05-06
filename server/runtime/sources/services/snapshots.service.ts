import db from "../database/connection";
import { DeviceRow, resolveDevice, verifyDeviceKeyIfConfigured } from "./devices.service";
import { sourceAppIdentityFromPayload } from "./source-app-identity";
import { updateCursor } from "./sync-cursors.service";
import { snapshotKeyFor } from "../utils/ids";
import { asObject, cleanText, jsonbParam, JsonObject, textOr } from "../utils/json";
import { toIso, toOptionalIso } from "../utils/time";

export const storeSnapshot = async (payload: JsonObject): Promise<JsonObject> => {
  const body = asObject(payload);
  const device: DeviceRow = await resolveDevice(body);
  await verifyDeviceKeyIfConfigured(device.id, body.deviceKey ?? body.device_key);
  const sourceApp = sourceAppIdentityFromPayload(body);

  const recordedAt = toIso(body.recordedAt ?? body.recorded_at ?? body.recordedAtIso ?? body.recorded_at_iso);
  const clientSentAt = toOptionalIso(
    body.clientSentAtIso ??
    body.client_sent_at_iso ??
    body.clientSentAt ??
    body.client_sent_at ??
    body.sentAtIso ??
    body.sent_at_iso
  );
  const snapshotKey = textOr(body.snapshotKey ?? body.snapshot_key, snapshotKeyFor(device.id, recordedAt));
  const permissionState = asObject(body.permissionState ?? body.permission_state);
  const healthConnectState = asObject(body.healthConnectState ?? body.health_connect_state);
  const locationState = asObject(body.locationState ?? body.location_state);

  const rows = await db.query<{ id: string }>(
    `INSERT INTO device_snapshots (
       owner_user_id, device_id, snapshot_key, source_app_version, source_package_name, recorded_at, client_sent_at, runtime_state, permission_state,
       health_connect_state, location_state, app_state, raw
     ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8::jsonb, $9::jsonb, $10::jsonb, $11::jsonb, $12::jsonb, $13::jsonb)
     ON CONFLICT (device_id, snapshot_key)
     DO UPDATE SET
       source_app_version = EXCLUDED.source_app_version,
       source_package_name = EXCLUDED.source_package_name,
       recorded_at = EXCLUDED.recorded_at,
       client_sent_at = EXCLUDED.client_sent_at,
       received_at = CURRENT_TIMESTAMP,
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
      sourceApp.sourceAppVersion,
      sourceApp.sourcePackageName,
      recordedAt,
      clientSentAt,
      jsonbParam(asObject(body.runtimeState ?? body.runtime_state)),
      jsonbParam(permissionState),
      jsonbParam(healthConnectState),
      jsonbParam(locationState),
      jsonbParam(asObject(body.appState ?? body.app_state)),
      jsonbParam(asObject(body.raw))
    ]
  );

  await db.query(
    `UPDATE devices
     SET last_seen_at = CURRENT_TIMESTAMP,
         permission_state = permission_state || $2::jsonb,
         meta = meta || $3::jsonb,
         updated_at = CURRENT_TIMESTAMP
     WHERE id = $1`,
    [
      device.id,
      jsonbParam(permissionState),
      jsonbParam(asObject(body.deviceMeta ?? body.device_meta))
    ]
  );
  await updateCursor(device.id, "device_state", snapshotKey);

  return { snapshotId: rows[0].id, snapshotKey };
};
