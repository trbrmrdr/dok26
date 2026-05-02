# Server API and storage

Документ фиксирует текущую chunk-based модель сервера.

## Storage model

Основные таблицы:

- `users` - минимальный пользователь или наблюдаемый человек.
- `devices` - телефон, часы, health layer или vendor bridge.
- `device_keys` - prefix/hash per-device upload key.
- `location_chunks` - GPS-точки пачками до 30 points.
- `health_chunks` - health samples пачками до 30 samples.
- `device_snapshots` - структурированный state-log устройства.
- `runtime_log_chunks` - runtime/device events пачками до 30 events.
- `sync_cursors` - последний принятый cursor/chunk по потокам.
- `device_map_latest` - read model для карты.
- `device_diagnostics_latest` - read model для диагностики.

Схема лежит в `server/schema.watch_guard_mvp.sql`.

## Почему chunks

Телефон отправляет компактные пачки, а сервер делает UPSERT по `(device_id, chunk_key)`.

Это нужно, чтобы:

- retry не создавал дубли;
- GPS/health/runtime logs не превращались в слишком частые одиночные insert;
- админка могла читать поток по chunk windows;
- сервер мог быстро строить summary/read models.

## Mobile API

Основной mobile API:

- `POST /api/mobile/devices/register`
- `GET /api/mobile/devices/:deviceId/bootstrap`
- `GET /api/mobile/devices/:deviceId/policy`
- `PATCH /api/mobile/devices/:deviceId/state`
- `POST /api/mobile/location/chunks`
- `POST /api/mobile/health/chunks`
- `POST /api/mobile/runtime/log-chunks`
- `POST /api/mobile/snapshots`
- `GET /api/mobile/sync/cursors/:deviceId`
- `POST /api/mobile/sync/ack`

Compatibility aliases `/api/ingest/*` и `/api/devices/register` могут оставаться только для старых клиентов и ручной диагностики.

## Payload contracts

Location chunk:

```json
{
  "deviceId": "server-device-id",
  "chunkKey": "loc:first:last:count",
  "sourceAdapterId": "gps_only",
  "points": [
    { "t": "2026-04-30T10:00:00.000Z", "lat": 59.9, "lon": 30.3, "acc": 42, "p": "gps" }
  ]
}
```

Health chunk:

```json
{
  "deviceId": "server-device-id",
  "chunkKey": "health:first:last:count",
  "sourceAdapterId": "haylou_fitcloud_sdk",
  "samples": [
    { "t": "2026-04-30T10:00:00.000Z", "hr": 82, "spo2": 97, "steps": 1400, "battery": 76 }
  ]
}
```

Runtime log chunk:

```json
{
  "deviceId": "server-device-id",
  "chunkKey": "runtime:first:last:count",
  "events": [
    {
      "t": "2026-04-30T10:00:00.000Z",
      "level": "info",
      "scope": "upload",
      "message": "Uploaded health chunk",
      "tags": ["upload", "health"],
      "operation": "upload_health_chunk",
      "stage": "response",
      "result": "success",
      "durationMs": 420,
      "context": {}
    }
  ]
}
```

Runtime events keep canonical diagnostic fields when they arrive at the top level or inside `context`: `tags`, `operation`, `stage`, `result`, `durationMs`, `adapterId`, `sourcePackageName`, `measuredAtIso`, `receivedAtIso`, `localRecordId`, `chunkKey`, `snapshotKey`, `error`, `stackTrace`.

Device snapshot:

```json
{
  "deviceId": "server-device-id",
  "snapshotKey": "local-device-state-row-id",
  "recordedAt": "2026-04-30T10:00:00.000Z",
  "runtimeState": {},
  "permissionState": {},
  "healthConnectState": {},
  "locationState": {},
  "appState": {},
  "raw": {}
}
```

## Admin API

Admin API живёт отдельно от mobile API:

- `/admin-api/resources/*` - generic resources;
- `/admin-api/devices/*` - device detail, chunks, snapshots, runtime logs;
- `/admin-api/devices/:deviceId/runtime-events` - expanded runtime log events with filters and pagination;
- `/admin-api/devices/:deviceId/diagnostic-window` - combined diagnostic window for GPS/health/runtime/snapshots;
- `/admin-api/charts/*` - health/location chart data;
- `/admin-api/map/*` - location GeoJSON.

Generic `/admin/:schema/:table` может оставаться fallback, но новые UI flows должны идти через `/admin-api/*`.
