# Сервер и база данных для MVP

## Что поменялось

Старое описание хранило GPS и health как одиночные строки `location_samples` / `sensor_samples`. Для текущей разработки это неудобно: много insert'ов, много запросов, сложно отлаживать удалённый телефон.

Новая схема хранит потоковые данные чанками:

- `devices` — телефон, часы, Health Connect virtual-device или vendor bridge.
- `device_keys` — короткий prefix и sha256 ключа устройства для диагностики и ingest.
- `location_chunks` — до 30 GPS-точек в одной записи.
- `health_chunks` — до 30 health samples в одной записи.
- `device_snapshots` — compact snapshot разрешений/runtime/Health Connect/location.
- `runtime_log_chunks` — до 30 runtime/log events в одной записи.
- `sync_cursors` — последний загруженный cursor по потокам.
- `device_map_latest` — read model для карты.
- `device_diagnostics_latest` — read model для удалённой диагностики.

## Почему чанки

Одна координата в одной строке быстро превращается в нечитаемую и дорогую историю. Для MVP телефон должен отправлять компактный пакет:

- 15-30 GPS-точек за интервал;
- 15-30 health samples за интервал;
- 15-30 runtime/log events за интервал.

Сервер делает `UPSERT` по `(device_id, chunk_key)`, поэтому повторная отправка одного и того же пакета не создаёт дубли.

## Основные таблицы

### users

Минимальный пользователь или наблюдаемый человек.

Ключевые поля:

- `id` — короткий серверный id.
- `external_user_key` — стабильный client/server key, если есть.
- `display_name`, `phone`, `phone_label`.
- `meta` — только расширения, не core filters.

### devices

Телефон создаётся как отдельное устройство. Через `stable_device_key` сервер связывает установку приложения, повторные upload'ы и будущие перепривязки.

`device_kind` не является ID и не участвует в уникальности. Это только классификатор источника данных: сейчас почти всегда можно слать `phone`, позже туда лягут `watch`, `health_layer`, `vendor_bridge`.

Ключевые поля:

- `id` — короткий серверный id.
- `owner_user_id`.
- `device_kind` — `phone`, `watch`, `health_layer`, `vendor_bridge`, `unknown`; только фильтр/диагностика, не identity.
- `platform` — `android`, `ios`, `web`, `server`, `unknown`.
- `stable_device_key` — главный ключ устройства внутри нашей системы. Его можно передать явно или сервер выведет его из `appInstallId` / `clientDeviceId`.
- `client_device_id`, `app_install_id`.
- `vendor`, `model`, `os_version`, `app_version`, `package_name`.
- `capabilities`, `permission_state`, `meta`.
- `last_seen_at`, `last_location_at`, `last_health_at`, `last_log_at`.

### device_keys

Таблица показывает, как сервер принимает ключи телефона.

- `device_id`.
- `key_type` — сейчас `install`, `dev_shared`, `api`.
- `key_prefix` — короткая видимая часть ключа.
- `key_hash` — sha256 полного ключа.
- `status`, `last_used_at`.

## Как делать уникальный device id

Серверный `devices.id` генерируется БД через `dok26.short_id()`. Мобильное приложение его не придумывает.

Мобильное приложение должно один раз создать и локально сохранить `appInstallId`, например UUID. При регистрации можно не передавать `stableDeviceKey`; сервер сам сделает mix:

```ts
stableDeviceKey =
  "wgdev_" + sha256(
    "watch_guard_device_v1|platform|packageName|vendor|model|appInstallId"
  ).slice(0, 32)
```

Практическая строка без SQL `CREATE`:

```text
stable_device_key = wgdev_<sha256(watch_guard_device_v1|android|com.example.watch_guard_flutter|HONOR|VER-N49|appInstallId)[0:32]>
```

Если приложение переустановили и `appInstallId` потерян, это будет новая установка и новый `stable_device_key`. Если нужен именно физический телефон через переустановки, позже можно добавить Android ID / vendor ID как `clientDeviceId`, но сырой ID лучше не хранить, только hash-mix.

### location_chunks

GPS хранится не отдельными координатами, а чанком.

- `chunk_key` — идемпотентный ключ пакета.
- `recorded_start_at`, `recorded_end_at`.
- `point_count` — 1-30.
- `first_latitude`, `first_longitude`.
- `last_latitude`, `last_longitude`.
- `min_accuracy_m`, `max_accuracy_m`.
- `bbox`.
- `path_geojson` — готовая геометрия для карты.
- `points` — compact JSON array: `t`, `lat`, `lon`, `acc`, `p`, `sp`, `alt`, `bearing`.

### health_chunks

Health Connect / BLE / Zepp App SDK / vendor cloud данные чанками.

- `chunk_key`.
- `recorded_start_at`, `recorded_end_at`.
- `sample_count` — 1-30.
- `samples` — compact JSON array: `t`, `hr`, `spo2`, `steps`, `battery`, `source`, `pkg`, `sampleMode`, `zeppAccountId`, `zeppDeviceId`, `sdkVersion`.
- `summary` — latest values и counts для быстрого просмотра.

### device_snapshots

Состояние телефона для удалённого debug.

- `runtime_state`.
- `permission_state`.
- `health_connect_state`.
- `location_state`.
- `app_state`.
- `raw`.

### runtime_log_chunks

Runtime logs для понимания проблем на телефоне без adb.

- `event_count` — 1-30.
- `max_level`.
- `scopes`.
- `events` — compact JSON array: `t`, `level`, `scope`, `message`, `context`.
- `summary`.

## API

### Регистрация телефона

`POST /api/devices/register`

```json
{
  "user": {
    "externalUserKey": "local-user-001",
    "displayName": "Alexandr"
  },
  "device": {
    "appInstallId": "local-install-uuid-created-on-first-launch",
    "deviceKind": "phone",
    "platform": "android",
    "vendor": "HONOR",
    "model": "VER-N49",
    "osVersion": "Android 16",
    "appVersion": "1.0.1+2",
    "packageName": "com.example.watch_guard_flutter",
    "permissionState": {
      "location": true,
      "backgroundLocation": true,
      "healthConnect": "partial"
    }
  },
  "deviceKey": "dev-local-secret"
}
```

### GPS chunk

`POST /api/ingest/location-chunk`

```json
{
  "stableDeviceKey": "honor-ver-n49-alexandr-main",
  "deviceKey": "dev-local-secret",
  "chunkKey": "gps-20260427-1430-0001",
  "points": [
    { "t": "2026-04-27T14:30:00Z", "lat": 59.9403, "lon": 30.62947, "acc": 600, "p": "gps_only" }
  ]
}
```

### Health chunk

`POST /api/ingest/health-chunk`

```json
{
  "stableDeviceKey": "honor-ver-n49-alexandr-main",
  "deviceKey": "dev-local-secret",
  "chunkKey": "hc-20260427-1430-0001",
  "sourceAdapterId": "health_connect",
  "samples": [
    { "t": "2026-04-27T14:30:00Z", "hr": 82, "spo2": 97, "steps": 1400, "source": "Health Connect" }
  ]
}
```

### Runtime logs

`POST /api/ingest/runtime-log-chunk`

```json
{
  "stableDeviceKey": "honor-ver-n49-alexandr-main",
  "deviceKey": "dev-local-secret",
  "chunkKey": "runtime-20260427-1430-0001",
  "events": [
    { "t": "2026-04-27T14:30:00Z", "level": "warn", "scope": "perm", "message": "Health Connect partial: READ_HEART_RATE only" }
  ]
}
```

### Snapshot

`POST /api/ingest/device-snapshot`

Сюда отправляются текущие permission/runtime/Health Connect states после запуска, resume, ошибки или смены разрешений.

### Read API

- `GET /api/map/devices`
- `GET /api/map/devices/:deviceId/location-chunks`
- `GET /api/diagnostics/devices`
- `GET /api/diagnostics/devices/:deviceId`

## Админка

React-admin показывает новые таблицы и views:

- `dok26.devices`
- `dok26.location_chunks`
- `dok26.health_chunks`
- `dok26.device_snapshots`
- `dok26.runtime_log_chunks`
- `dok26.device_map_latest`
- `dok26.device_diagnostics_latest`

## Следующий контекст

Порядок реализации вынесен в `04_server_next_context_tasks.md`.

Две большие задачи:

- разнести mobile API по отдельным route modules и подключить Flutter upload;
- сделать полноценный admin API/admin UI с фильтрами, сортировкой, пагинацией, графиками health/GPS и картой.
