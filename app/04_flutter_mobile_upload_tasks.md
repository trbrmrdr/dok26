# Flutter Mobile Upload Tasks

Документ для следующего шага: подключить реальное Flutter-приложение к новому mobile API. Сейчас приоритет Android. Web должен продолжать открываться и показывать доступную локальную информацию, но Android-only сборщики и background runtime на web не включать.

## Текущий контекст

- Backend mobile API уже разнесён по `server/runtime/sources/routes/mobile/*`.
- Старые aliases `/api/ingest/*` оставлены, но новый Flutter-клиент должен использовать `/api/mobile/*`.
- Локальный outbox уже есть в SQLite через `app/lib/core/services/local_database_backend_io.dart`.
- Текущий upload loop уже есть в `app/lib/core/services/upload_service.dart`, `app/lib/core/state/background_runtime.dart`, `app/lib/core/state/app_controller_runtime.dart`.
- UI настроек upload уже находится в `app/lib/features/screens/profile_screen.dart`.
- UI локальной очереди и последних записей уже находится в `app/lib/features/screens/data_screen.dart`.

## Backend Routes Для Flutter

Использовать base URL из `AppSettings.serverBaseUrl`. Если пользователь ввёл URL без `/api`, `_apiUri` должен сам добавить `/api`.

Новые routes:

- `POST /api/mobile/devices/register`
- `GET /api/mobile/devices/:deviceId/bootstrap`
- `PATCH /api/mobile/devices/:deviceId/state`
- `POST /api/mobile/location/chunks`
- `POST /api/mobile/health/chunks`
- `POST /api/mobile/runtime/log-chunks`
- `POST /api/mobile/snapshots`
- `GET /api/mobile/sync/cursors/:deviceId`
- `POST /api/mobile/sync/ack`

Compatibility routes пока оставить только как fallback для ручной проверки:

- `POST /api/devices/register`
- `POST /api/ingest/location-chunk`
- `POST /api/ingest/health-chunk`
- `POST /api/ingest/runtime-log-chunk`
- `POST /api/ingest/device-snapshot`

## Файлы Flutter, Которые Нужно Менять

Основной upload-клиент:

- `app/lib/core/services/upload_service.dart`

Persist server identity:

- `app/lib/core/services/local_cache_service.dart`
- `app/lib/core/layers/storage_layer.dart`
- возможно `app/lib/core/models/forms.dart`, если решишь хранить server device id в settings, но лучше отдельным prefs ключом, а не пользовательской настройкой.

Runtime hooks:

- `app/lib/core/state/background_runtime.dart`
- `app/lib/core/state/app_controller_runtime.dart`

UI:

- `app/lib/features/screens/profile_screen.dart`
- `app/lib/features/screens/data_screen.dart`
- при необходимости `app/lib/features/widgets/layer_ui.dart`

Не трогать backend routes из Flutter-задачи, кроме явной необходимости. Серверные routes уже лежат в:

- `server/runtime/sources/routes/mobile/*.ts`
- `server/runtime/sources/services/*.service.ts`

## Что Реализовать В UploadService

1. Переключить paths:

- registration: `/mobile/devices/register`
- location chunks: `/mobile/location/chunks`
- health chunks: `/mobile/health/chunks`
- device snapshots: `/mobile/snapshots`
- runtime logs: `/mobile/runtime/log-chunks`
- cursors: `/mobile/sync/cursors/:deviceId`
- ack: `/mobile/sync/ack`

2. Регистрация устройства:

- `appInstallId` брать через `AppPrefsStore.loadOrCreateAppInstallId()`.
- `stableDeviceKey` не генерировать на клиенте по умолчанию.
- Передавать `stableDeviceKey` только если пользователь явно задал `serverStableDeviceKey`.
- Если override пустой, отправлять только `appInstallId`, `platform`, `packageName`, `vendor/model` если доступны.
- Сервер сам создаст `stable_device_key`.
- Сохранить из ответа `device.id` и `device.stable_device_key` в prefs, например:
  - `watch_guard.server_device_id.v1`
  - `watch_guard.server_stable_device_key.v1`
  - `watch_guard.server_registered_at_iso.v1`

3. Bootstrap:

- После успешной регистрации вызвать `GET /mobile/devices/:deviceId/bootstrap`.
- Использовать ответ только как read-state: показать в UI server cursors/latest, но не удалять локальные queued rows.
- Если bootstrap не прошёл, upload не должен падать, если registration уже успешна.

4. Chunk keys:

- Для location chunk явно отправлять `chunkKey`.
- Для health chunk явно отправлять `chunkKey`.
- Snapshot уже может использовать `DeviceStateRecord.id` как `snapshotKey`.
- Формат ключа должен быть стабильным для retry одной и той же пачки:
  - location: `loc:<firstLocalId>:<lastLocalId>:<count>`
  - health: `health:<firstLocalId>:<lastLocalId>:<count>`
  - runtime logs: `runtime:<firstEventId>:<lastEventId>:<count>`
- Не использовать timestamp `now` в `chunkKey`, иначе retry создаст новый chunk.

5. Upload order:

- register device;
- optionally bootstrap;
- upload location chunk;
- upload health chunk;
- upload device snapshots;
- upload runtime log chunk;
- mark local rows uploaded only after HTTP 2xx;
- call `/mobile/sync/ack` after each accepted chunk if useful for local diagnostics.

6. Error policy:

- При network/server ошибке не менять `upload_state` на `uploaded`.
- Не блокировать GPS/Health/background runtime.
- Логировать через `runtimeLog('upload', ...)`.
- В `UploadRunResult` добавить поля для `serverDeviceId`, `lastError`, `lastUploadedChunkKeys`, если это помогает UI.

## Payload Mapping

Location:

`DeviceLocationRecord[] -> POST /mobile/location/chunks`

```json
{
  "deviceId": "server-device-id",
  "chunkKey": "loc:first:last:count",
  "sourceAdapterId": "gps_only",
  "points": [
    { "t": "measuredAtIso", "lat": 59.9, "lon": 30.3, "acc": 42, "p": "gps" }
  ]
}
```

Health:

`DeviceVitalRecord[] + DeviceMetricRecord[] -> POST /mobile/health/chunks`

```json
{
  "deviceId": "server-device-id",
  "chunkKey": "health:first:last:count",
  "sourceAdapterId": "android_health_background",
  "samples": [
    { "t": "measuredAtIso", "hr": 82, "spo2": 97, "battery": 76, "source": "Health Connect", "pkg": "..." },
    { "t": "measuredAtIso", "steps": 1400, "source": "Health Connect", "pkg": "..." }
  ]
}
```

Snapshot:

`DeviceStateRecord + PlatformRuntimeSnapshot -> POST /mobile/snapshots`

```json
{
  "deviceId": "server-device-id",
  "snapshotKey": "local-device-state-row-id",
  "recordedAt": "recordedAtIso",
  "runtimeState": {},
  "permissionState": {},
  "healthConnectState": {},
  "locationState": {},
  "appState": {},
  "raw": {}
}
```

Runtime logs:

`runtimeLog events -> POST /mobile/runtime/log-chunks`

```json
{
  "deviceId": "server-device-id",
  "chunkKey": "runtime:first:last:count",
  "events": [
    { "t": "recordedAtIso", "level": "info", "scope": "upload", "message": "Uploaded location chunk", "context": {} }
  ]
}
```

Если runtime logs пока не хранятся как локальная outbox-таблица, сначала отправлять только важные события текущего upload run или отложить этот endpoint до появления persistent log queue. Это не должно блокировать GPS/health upload.

## UI Для Реального Приложения

Profile screen:

- Оставить `Server URL`, `Ingest API key`, `Device key`, `Stable device key override`.
- Добавить read-only блок server registration:
  - server device id;
  - server stable device key;
  - last registration time;
  - last bootstrap status;
  - last upload error.
- Добавить action button `Проверить сервер`:
  - регистрирует устройство;
  - вызывает bootstrap;
  - показывает результат через flash/runtime log.
- Не показывать пользователю старые `/api/ingest/*` routes.

Data screen:

- Оставить локальные counts.
- Добавить server sync summary:
  - last accepted location chunk key;
  - last accepted health chunk key;
  - last accepted device state key;
  - pending local rows;
  - last upload status/error.
- Это должна быть диагностическая лента, а не отдельный сложный dashboard.

Android behavior:

- Upload loop работает из `BackgroundRuntime` и `AppControllerRuntime`.
- Health Connect/GPS permissions остаются в существующих layers.
- Если сервер недоступен, сбор данных продолжается локально.

Web behavior:

- Не включать Android-only background loops.
- Web может показывать настройки, локальную debug-информацию и ручную server check кнопку.
- Health Connect, BLE и background location на web показывать как недоступные, без ошибок.
- Если browser CORS/server URL позволяет, ручной upload/test может работать, но это не основной сценарий.

## Проверка

Flutter:

```bash
cd app
flutter analyze
flutter test
flutter build apk --debug
```

Server перед ручной проверкой:

```bash
cd server/runtime
npm run type-check
npm run build
```

Ручной Android сценарий:

1. Указать `Server URL`.
2. Включить `Upload enabled`.
3. Нажать `Проверить сервер`.
4. Убедиться, что появился server device id.
5. Дать permissions для GPS/Health Connect.
6. Дождаться локальных location/health/device-state rows.
7. Дождаться upload loop или запустить forced upload из debug-кнопки, если добавлена.
8. Проверить, что pending rows уменьшаются только после HTTP 2xx.
9. Повторить upload с тем же `chunkKey` и убедиться, что server не создаёт дубль.

Acceptance criteria:

- Телефон регистрируется только по `appInstallId`.
- `stable_device_key` создаёт сервер, если override пустой.
- Flutter хранит `device.id` и использует его в upload payload.
- Chunks не больше 30 items.
- Retry одного chunk не создаёт дубль.
- Android runtime не блокируется при недоступном сервере.
- Web сборка не ломается от Android-only функций.
