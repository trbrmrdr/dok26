# Admin linked phone geo scope

Date: 2026-04-30

Context:
- One physical Android phone can appear in the server DB as multiple `devices` rows.
- Normal APK update should keep the same locally stored server stable key.
- Debug/release builds, app reinstall, changed package/storage, or older app versions can create a new server `device_id`.
- Existing admin views read GPS/health strictly by one `device_id`, so older/debug data becomes hidden even when it belongs to the same physical phone.

Decision:
- Do not change the database schema.
- Do not change the mobile app or upload payloads.
- Do not rewrite old rows.
- Add admin-only read scopes:
  - `single`: selected `device_id` only.
  - `linked`: same owner + same physical phone signature where possible.
  - `owner`: all devices for the same owner/profile.
- App version and package name are diagnostic filters, not identity boundaries.

Implementation plan:
- Add server helper to resolve a selected device into scope device ids.
- Update admin device detail, location chunks, charts, and map queries to support `scope`.
- Return `source_device_id`, `app_version`, `package_name`, and label/status with GPS/health rows.
- Add an admin UI control to switch scope and show which device ids are included.

Follow-up: admin row deletion
- The resource API already has `DELETE /admin-api/resources/:resource/:id` and bulk `DELETE /admin-api/resources/:resource`.
- The admin data provider already calls these endpoints for single and bulk delete.
- The generic table UI had row selection disabled with `bulkActionButtons={false}`.
- Enable bulk row selection/delete in the shared `AutoList` for writable resources only.
- Keep `device_map_latest` and `device_diagnostics_latest` read-only in the UI and API.

Follow-up: app registration after admin deletion
- Deleting `users` cascades to `devices` and all child data by DB foreign keys.
- Deleting `devices` cascades only that device's keys/chunks/snapshots/logs.
- The app keeps `serverDeviceId` locally after admin deletion, so uploads can fail with 404/401 until it registers again.
- Fix client upload bootstrap: validate cached `serverDeviceId` with `/mobile/devices/:id/bootstrap` before upload.
- If bootstrap/upload returns stale registration statuses 401/404/410, clear only server registration fields and register again with the same app install id/stable device key.

Follow-up: duplicate devices with same app install id
- Observed duplicate rows with the same `owner_user_id`, `app_install_id`, model, app version and package, but different `stable_device_key`.
- Root cause: stale-registration recovery cleared `serverStableDeviceKey`, so `loadOrCreateServerStableDeviceKey` generated a new local stable key.
- Client fix: stale registration reset must clear only `serverDeviceId`, not stable identity; empty stable keys are derived deterministically from `appInstallId`.
- Server fix: registration is serialized per `app_install_id` and updates/returns the oldest matching device by `app_install_id` before trying `ON CONFLICT(stable_device_key)`.
- Server fix: bootstrap, upload device resolution, policy and state updates canonicalize duplicate ids back to the oldest row with the same `app_install_id`.
- Existing duplicate rows are not auto-deleted to avoid accidental data loss; after the fix, future registration should converge back to the canonical row.
