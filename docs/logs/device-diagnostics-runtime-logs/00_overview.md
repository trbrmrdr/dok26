# Общая постановка: device identity, полные логи, диагностика

Дата: 2026-04-30

Эта папка фиксирует большую задачу так, чтобы её можно было делать в отдельных контекстах и не смешивать ответственность.

## Главные решения

1. `stable_device_key` - стабильная identity конкретного девайса/установки в нашей системе. Она не зависит от версии приложения, build number, package diagnostics, разрешений, runtime state или того, какие данные пришли.
2. `app_version`, `package_name`, `vendor`, `model`, `os_version`, `platform`, `device_kind`, `capabilities`, `permission_state`, `meta` - диагностические поля. Они помогают понять, с какого устройства/билда пришли данные, но не должны сами создавать новый девайс при обычном обновлении.
3. `device_snapshots` трактуем как структурированный девайсовый state-log на момент времени: runtime, permissions, health layer, GPS, upload/server policy, active adapter, build/runtime identity.
4. Полный девайсовый лог должен сохраняться на телефоне, отображаться в текущей системе логов приложения и отправляться на сервер чанками.
5. Серверную таблицу `runtime_log_chunks` пока считаем достаточной: events лежат в JSONB, быстрые фильтры есть через `event_count`, `max_level`, `scopes`, `recorded_start_at`, `recorded_end_at`.
6. Server audit events пока не делаем. Это отдельная будущая таблица для rejected ingest/auth/rate-limit, но не текущий фокус.

## Разделение на контексты

### Контекст 1. Телефон: full runtime log outbox

Файл: `01_mobile_runtime_logs_outbox.md`

Задача: собрать полный лог на телефоне, сохранить его в локальную outbox-модель, не сломать текущий экран логов в приложении, отправлять чанками без лишней нагрузки на телефон.

Важное уточнение: после успешной отправки логи пока не удаляем. На раннем этапе они должны накопиться локально, чтобы можно было сравнивать телефон и сервер. Cleanup/retention делаем в самом конце отдельным шагом.

### Контекст 2. Сервер: ingest и хранение runtime events

Файл: `02_server_runtime_logs_ingest.md`

Задача: принять расширенный формат runtime events, не потерять `tags/context/operation/stage/result`, сохранить в текущую `runtime_log_chunks`, дать админке read endpoint для развёрнутых событий.

### Контекст 3. Админка: диагностическая утилита

Файл: `03_admin_diagnostics_tool.md`

Задача: сделать UI, где GPS, health layer, snapshots и runtime logs читаются как единая временная история с общим `from/to`, выделением строк и синхронной подсветкой.

## Что уже есть

На сервере уже есть таблицы:

- `devices`
- `device_keys`
- `sync_cursors`
- `location_chunks`
- `health_chunks`
- `device_snapshots`
- `runtime_log_chunks`

Flutter уже отправляет:

- GPS -> `/mobile/location/chunks`
- health -> `/mobile/health/chunks`
- device snapshots -> `/mobile/snapshots`
- runtime logs -> `/mobile/runtime/log-chunks`

GPS, health и device state уже живут в локальной SQLite-очереди. Runtime logs пока лежат в `SharedPreferences` и сохраняются выборочно.

Админка уже имеет device detail screen со scope `single/linked/owner`, фильтрами по app version/package/device record/status, GPS chart/map, health chart, runtime log chunks и snapshots. Но runtime logs пока отображаются как chunks, а не как развёрнутые события.

## Порядок работы

1. Сначала телефонный outbox и полный runtime log: без этого админке нечего качественно читать.
2. Параллельно или сразу после этого серверный ingest/read endpoint для expanded runtime events.
3. После появления нормальных событий - диагностическая админ-утилита.
4. Удаление/retention локальных логов на телефоне - только в самом конце, когда будет понятно, что сервер всё принимает стабильно.

## Правила, которые нельзя потерять

- Текущий экран/консоль логов в приложении должен продолжить работать.
- Новая база логов на телефоне должна стать источником для upload, но не должна ухудшить локальное отображение.
- Секреты, токены, device keys, stable keys и auth headers должны редактироваться до записи и до отправки.
- Логи должны иметь точные даты: `recorded_at_iso`/`t`, `created_at_iso`, а для network/upload также время отправки и ответа.
- Пустые или странные health-layer приходы должны быть видны в логах, даже если позже мы решим не отправлять их как полноценные health samples.
- Оптимизацию шума и удаление старого хвоста делаем после того, как накопим реальные данные.

