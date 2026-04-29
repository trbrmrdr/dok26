# Server Next Context Tasks

Этот файл нужен как передача задачи в следующий контекст. База описана в `schema.watch_guard_mvp.sql`, смысл схемы и payload'ы описаны в `03_server_db_mvp.md`.

## Текущий статус

- Express runtime уже есть в `server/runtime`.
- Postgres connection layer уже есть.
- SQL-схема уже переведена на chunk-based модель.
- Минимальный ingest сейчас лежит в одном файле `runtime/sources/routes/ingest.ts`.
- React-admin уже есть в `server/admin_panel`, но пока это generic CRUD без нормальных фильтров/таблиц/графиков/карты.
- Базу данных пользователь создаёт и применяет сам.

## Главный принцип следующей работы

Не разращивать один route file. Разделить API на маленькие предметные роуты и сервисы:

- mobile API отдельно;
- admin API отдельно;
- общие SQL helpers отдельно;
- визуальную админку отдельно от generic CRUD.

## Большая задача 1. API для мобильного приложения

Цель: приложение должно регистрировать телефон, отправлять GPS/health/runtime chunks и получать серверное состояние без ручной админки.

### 1.1. Разнести backend routes

Создать структуру:

```text
server/runtime/sources/routes/
  index.ts
  health.ts
  admin.ts
  mobile/
    index.ts
    devices.ts
    location.ts
    health-data.ts
    runtime-logs.ts
    snapshots.ts
    sync.ts
  admin-api/
    index.ts
    resources.ts
    devices.ts
    charts.ts
    map.ts
server/runtime/sources/services/
  devices.service.ts
  location-chunks.service.ts
  health-chunks.service.ts
  runtime-log-chunks.service.ts
  snapshots.service.ts
  sync-cursors.service.ts
server/runtime/sources/utils/
  ids.ts
  json.ts
  time.ts
  pagination.ts
  filters.ts
```

Правило: route только валидирует HTTP и вызывает service. SQL не держать внутри route, кроме совсем коротких read-only запросов.

### 1.2. Mobile endpoints

Сделать и документировать:

- `POST /api/mobile/devices/register`
- `GET /api/mobile/devices/:deviceId/bootstrap`
- `PATCH /api/mobile/devices/:deviceId/state`
- `POST /api/mobile/location/chunks`
- `POST /api/mobile/health/chunks`
- `POST /api/mobile/runtime/log-chunks`
- `POST /api/mobile/snapshots`
- `GET /api/mobile/sync/cursors/:deviceId`
- `POST /api/mobile/sync/ack`

Оставить старые `/api/ingest/*` как compatibility aliases или удалить только после подключения Flutter.

### 1.3. Device identity

Принять правило:

- Flutter создаёт `appInstallId` один раз и хранит локально.
- Сервер создаёт `devices.id` через `dok26.short_id()`.
- Сервер создаёт `stable_device_key`, если клиент не прислал его явно.
- `device_kind` не identity, только фильтр/диагностика.

Нужно проверить по Flutter-коду, где лучше хранить `appInstallId`:

- `SharedPreferences` для MVP;
- позже secure storage, если появится auth/security layer.

### 1.4. Payload из Flutter

Перед интеграцией проанализировать текущие классы Flutter:

- `app/lib/core/models/local_records.dart`
- `app/lib/core/services/local_database_backend_io.dart`
- `app/lib/core/state/background_runtime.dart`
- `app/lib/core/state/app_controller_runtime.dart`
- `app/lib/core/models/platform_bridge_models.dart`
- `app/lib/core/runtime/runtime_log.dart`

После анализа сделать client mapper:

```text
DeviceLocationRecord[] -> location chunk JSON
DeviceVitalRecord[] + DeviceMetricRecord[] -> health chunk JSON
DeviceStateRecord + PlatformRuntimeSnapshot -> device snapshot JSON
runtimeLog events -> runtime log chunk JSON
```

### 1.5. Upload policy в приложении

Сделать правила для Flutter:

- отправлять chunks по 15-30 items;
- использовать `chunkKey`, чтобы retry не создавал дубль;
- после успешной отправки менять локальный `upload_state` на `uploaded`;
- при ошибке оставлять `queued`;
- не блокировать runtime, если сервер недоступен;
- отправлять `device-snapshot` после запуска, resume, смены permissions и Health Connect ошибки.

### 1.6. Acceptance criteria для mobile API

- Можно зарегистрировать телефон только с `appInstallId`.
- Повторная регистрация того же телефона обновляет `devices`, а не создаёт дубль.
- Повторный upload одного `chunkKey` обновляет chunk, а не создаёт дубль.
- `GET /api/mobile/sync/cursors/:deviceId` возвращает cursor по `location`, `health`, `runtime_logs`, `device_state`.
- Flutter может отправить последние локальные GPS/health/runtime данные без ручной админки.

## Большая задача 2. Админка и admin API

Цель: админка должна быть рабочим инструментом разработки, а не просто generic CRUD.

### 2.1. Admin API отдельно от generic CRUD

Сделать отдельные endpoints:

- `GET /admin-api/resources/:resource`
- `GET /admin-api/resources/:resource/:id`
- `POST /admin-api/resources/:resource`
- `PATCH /admin-api/resources/:resource/:id`
- `DELETE /admin-api/resources/:resource/:id`
- `GET /admin-api/devices`
- `GET /admin-api/devices/:deviceId`
- `GET /admin-api/devices/:deviceId/location-chunks`
- `GET /admin-api/devices/:deviceId/health-chunks`
- `GET /admin-api/devices/:deviceId/runtime-log-chunks`
- `GET /admin-api/devices/:deviceId/snapshots`
- `GET /admin-api/charts/devices/:deviceId/health`
- `GET /admin-api/charts/devices/:deviceId/location-volume`
- `GET /admin-api/map/devices/:deviceId/location-geojson`

Generic `/admin/:schema/:table` можно оставить как fallback, но новую админку лучше вести через `/admin-api/*`.

### 2.2. Таблицы админки

Для всех основных ресурсов сделать:

- пагинация;
- сортировка по любому разрешённому столбцу;
- фильтры по ключевым полям;
- редактирование записи;
- просмотр JSONB в нормальном виде;
- быстрый переход от device к chunks/logs/snapshots.

Ресурсы:

- `users`
- `devices`
- `device_keys`
- `sync_cursors`
- `location_chunks`
- `health_chunks`
- `device_snapshots`
- `runtime_log_chunks`
- `device_map_latest`
- `device_diagnostics_latest`

### 2.3. Фильтры и сортировка

Сделать shared admin query contract:

```text
?page=1&perPage=25&sort=recorded_end_at&order=DESC&filter[field]=value
```

Фильтры минимум:

- `device_id`
- `owner_user_id`
- `stable_device_key`
- `device_kind`
- `platform`
- `vendor`
- `model`
- `status`
- `recorded_start_at_from`
- `recorded_end_at_to`
- `max_level`
- `sync_scope`

### 2.4. Device detail screen

Сделать отдельную страницу телефона:

- карточка устройства: model, platform, app_version, permissions, last_seen;
- последние health chunks;
- последние GPS chunks;
- последние runtime logs;
- последние snapshots;
- кнопки открыть raw JSON.

### 2.5. Health графики

Для телефона отрисовать:

- heart rate по времени;
- SpO2 по времени;
- steps по времени;
- battery по времени, если есть;
- таблицу health chunks под графиком.

Admin API должен отдавать уже развёрнутые points из `health_chunks.samples`, чтобы frontend не парсил весь JSONB вручную.

### 2.6. GPS графики и карта

Для телефона отрисовать:

- график количества координат по времени (`point_count` по chunks);
- график accuracy по времени (`max_accuracy_m` / `min_accuracy_m`);
- таблицу GPS chunks;
- при выборе строки/chunk показывать путь на карте.

Карта:

- Google Maps или другой provider через отдельный компонент;
- использовать `path_geojson` из `location_chunks`;
- показывать marker последней точки;
- показывать bbox/fitBounds для выбранного chunk;
- если ключа Google Maps нет, показывать fallback JSON/координаты без падения UI.

### 2.7. Admin UI структура

Предложенная структура:

```text
server/admin_panel/src/
  App.tsx
  resources.ts
  dataProvider.ts
  authProvider.ts
  components/
    AutoResource.tsx
    JsonField.tsx
    DateRangeFilter.tsx
  pages/
    DevicesPage.tsx
    DeviceShowPage.tsx
    HealthChartsPage.tsx
    LocationMapPage.tsx
  api/
    adminApi.ts
    resourcesApi.ts
    devicesApi.ts
  charts/
    HealthChart.tsx
    LocationVolumeChart.tsx
  map/
    DeviceLocationMap.tsx
```

### 2.8. Acceptance criteria для админки

- Админка открывается и показывает все основные таблицы.
- По каждой таблице работает пагинация, сортировка, фильтры.
- Можно открыть device и увидеть последние GPS/health/log/snapshot записи.
- Можно выбрать GPS chunk и увидеть путь на карте.
- Можно увидеть health-графики по времени.
- JSONB поля читаемы и редактируемы без ручного копания в сыром textarea там, где это возможно.

## Что не делать в следующем контексте

- Не делать сложную auth-модель пользователей.
- Не добавлять background workers.
- Не подключать PostGIS до тех пор, пока GeoJSON достаточно.
- Не хранить каждую GPS-точку отдельной строкой.
- Не смешивать mobile API и admin API в одном route file.
- Не ломать старый generic admin CRUD до появления нового admin API.

## Команды проверки

```bash
cd /Users/trbrmrdr/Documents/Project/Spi.Ski/dok26/server/runtime
npm run type-check
npm run build

cd /Users/trbrmrdr/Documents/Project/Spi.Ski/dok26/server/admin_panel
npm run type-check
npm run build
```
