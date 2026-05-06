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

`devices.app_version` и `devices.package_name` являются latest/current полями карточки устройства. Историческая версия приложения хранится на source tables:

- `location_chunks.source_app_version` / `source_package_name`;
- `health_chunks.source_app_version` / `source_package_name`;
- `device_snapshots.source_app_version` / `source_package_name`;
- `runtime_log_chunks.source_app_version` / `source_package_name`.

Старые chunks без этих полей не backfill-ятся. Admin read paths показывают их через fallback к текущим `devices.app_version` / `devices.package_name`.

Для диагностики задержек ingest новые chunks/snapshots хранят независимые отметки времени:

- `recorded_*` / `t` - когда источник измерил GPS/health/log/snapshot;
- `receivedAtIso` внутри GPS points и health samples - когда мобильное приложение получило локальную запись от OS/health layer;
- `client_sent_at` - когда мобильный клиент начал HTTP upload chunk/snapshot;
- `received_at` - когда сервер принял chunk/snapshot;
- `listed_at` не хранится в БД, а добавляется admin API в diagnostic window как время выдачи строки в админку.

## Почему chunks

Телефон отправляет компактные пачки, а сервер делает UPSERT по `(device_id, chunk_key)`.

Это нужно, чтобы:

- retry не создавал дубли;
- GPS/health/runtime logs не превращались в слишком частые одиночные insert;
- админка могла читать поток по chunk windows;
- сервер мог быстро строить summary/read models.

Location ingest перед записью сжимает последовательные GPS-дубли: если несколько соседних точек остаются в радиусе 1 м от начала серии, сервер сохраняет первую и последнюю точку этой серии. SQL-схема и лимит до 30 points на chunk при этом не меняются. В `location_chunks.meta.locationCompression` сохраняются raw/stored/dropped counts и параметры алгоритма.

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
  "sourceAppVersion": "1.0.1+34",
  "sourcePackageName": "online.dok26.watchguard",
  "clientSentAtIso": "2026-04-30T10:00:05.000Z",
  "sourceAdapterId": "gps_only",
  "points": [
    { "t": "2026-04-30T10:00:00.000Z", "receivedAtIso": "2026-04-30T10:00:01.000Z", "lat": 59.9, "lon": 30.3, "acc": 42, "p": "gps" }
  ]
}
```

Health chunk:

```json
{
  "deviceId": "server-device-id",
  "chunkKey": "health:first:last:count",
  "sourceAppVersion": "1.0.1+34",
  "sourcePackageName": "online.dok26.watchguard",
  "clientSentAtIso": "2026-04-30T10:00:05.000Z",
  "sourceAdapterId": "haylou_fitcloud_sdk",
  "samples": [
    { "t": "2026-04-30T10:00:00.000Z", "receivedAtIso": "2026-04-30T10:00:01.000Z", "hr": 82, "spo2": 97, "steps": 1400, "battery": 76 }
  ]
}
```

Runtime log chunk:

```json
{
  "deviceId": "server-device-id",
  "chunkKey": "runtime:first:last:count",
  "sourceAppVersion": "1.0.1+34",
  "sourcePackageName": "online.dok26.watchguard",
  "clientSentAtIso": "2026-04-30T10:00:05.000Z",
  "events": [
    {
      "eventId": "rt-1778072613848305-432",
      "localRecordId": "rt-1778072613848305-432",
      "t": "2026-04-30T10:00:00.000Z",
      "level": "info",
      "scope": "upload",
      "message": "Uploaded health chunk",
      "tags": ["upload", "health"],
      "operation": "upload_health_chunk",
      "stage": "response",
      "result": "success",
      "durationMs": 420,
      "sentAtIso": "2026-04-30T10:00:05.000Z",
      "context": {}
    }
  ]
}
```

Runtime events keep canonical diagnostic fields when they arrive at the top level or inside `context`: `eventId`, `tags`, `operation`, `stage`, `result`, `durationMs`, `adapterId`, `sourcePackageName`, `sentAtIso`, `measuredAtIso`, `receivedAtIso`, `localRecordId`, `chunkKey`, `snapshotKey`, `error`, `stackTrace`.

Device snapshot:

```json
{
  "deviceId": "server-device-id",
  "snapshotKey": "local-device-state-row-id",
  "sourceAppVersion": "1.0.1+34",
  "sourcePackageName": "online.dok26.watchguard",
  "clientSentAtIso": "2026-04-30T10:00:05.000Z",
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
