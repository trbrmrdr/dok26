# Аудит модульной архитектуры dok26

Дата: 2026-04-30

Режим: отдельная внешняя проверка текущего состояния, без смешивания с общим планом проекта.

## Целевая модель

- Каждый сборщик данных работает отдельно: GPS, Health Connect, BLE/часы, device state, runtime logs, update-check.
- UI не управляет внутренней логикой напрямую, а только запускает permission-flow, ручные запросы и показывает состояние.
- Локальное приложение сначала пишет данные в локальную pending-очередь.
- Upload читает только pending-очередь, отправляет независимые chunks и помечает строки uploaded только после успешного ответа сервера.
- Сервер принимает нормализованные chunks, защищает ingest, хранит идемпотентные ключи и отдаёт read-models для админки.
- Админка показывает общую карточку телефона, историю событий, health-графики и гео-трек.

## Что уже работает

- Flutter-слои разделены: `PermissionsLayer`, `GpsLayer`, `StorageLayer`, `WatchLayer`, `BackgroundRuntime`, `UploadService`.
- Локальная очередь есть для GPS, health metrics/vitals и device state.
- Upload отправляет location, health и device state независимо; сбой одного потока не блокирует остальные.
- Серверные routes уже разделены на mobile/admin/admin-api modules.
- Сервер хранит `devices`, `location_chunks`, `health_chunks`, `device_snapshots`, `runtime_log_chunks`, `sync_cursors`.
- Ingest endpoints идемпотентны через `(device_id, chunk_key)` / `(device_id, snapshot_key)`.
- Есть rate limit, max chunk size 30 и read-models `device_map_latest`, `device_diagnostics_latest`.
- Админка уже имеет device detail screen с counts, recent rows, health chart и fallback SVG-картой трека.

## Исправлено в этой задаче

- Production server больше не должен стартовать без `DB_*` и `ADMIN_*` env-настроек.
- Deployment-wide ingest key удалён из текущей серверной модели, чтобы env-флаг не мог случайно сломать upload текущих APK.
- CORS в production больше не открывается для любого origin при пустом `CORS_ORIGINS`.
- Mobile upload больше не зависит от общего ingest key или скрытых profile overrides.
- Мобильный API-адрес теперь берётся из встроенного production default или явного `WATCH_GUARD_SERVER_URL`; старые сохранённые profile overrides не влияют на канал.
- Если у устройства есть зарегистрированный `device_key`, последующие chunks без него отклоняются.
- Профиль больше не показывает редактируемые server URL, ingest key, device key и stable key; проверка сервера осталась отдельной кнопкой со статусом.
- Stable device key теперь создаётся телефоном автоматически и уходит в register payload, чтобы устройством можно было управлять со стороны сервера без ручного ввода в приложении.
- Permission Center больше не переоткрывается автоматически после каждого resume и не запускает цепочку всех системных разрешений подряд; после одного системного шага следующий запускается пользователем.
- Дефолтные интервалы приведены к частому MVP-режиму: watch freshness 60 секунд, foreground watch tick 30 секунд, GPS 60 секунд, poor accuracy retry 30 секунд, upload 30 секунд.
- Location ingest отбрасывает координаты вне диапазонов latitude/longitude.
- Runtime logs в приложении теперь сохраняются в локальный pending-store и отправляются отдельным `/mobile/runtime/log-chunks` потоком; шумные heartbeat/skipped-сообщения не сохраняются, чтобы не создать вечный upload-loop.
- `.env.example` больше не публикует реальные/старые значения как рекомендуемые секреты.

## Оставшиеся риски

- В production нужно реально задать сильный `ADMIN_PASSWORD`; mobile upload сейчас не зависит от общего ingest key.
- Per-device key теперь создаётся приложением автоматически при регистрации. Старые устройства без зарегистрированного ключа не ломаются, но будут защищены per-device key после повторной регистрации/проверки сервера.
- Runtime logs хранятся в SharedPreferences, а не в SQLite; для MVP достаточно, но для больших логов лучше вынести в локальную таблицу.
- Health Connect и BLE зависят от Android runtime/permissions; без реального устройства это статически проверить нельзя.
- Админская карта сейчас fallback SVG без настоящей картографической подложки и без группировки треков по остановкам/сессиям.

## Следующий план фиксов

1. Перевести per-device key в обязательный режим для новых production-регистраций и показать ключевой статус в админке.
2. Добавить SQLite-таблицу `runtime_log_samples`, чтобы runtime logs были тем же outbox-паттерном, что GPS/health/state.
3. Добавить server-side audit log для rejected ingest/auth/rate-limit событий.
4. Добавить device detail timeline: GPS chunks, health samples, snapshots и runtime events на одной горизонтальной шкале.
5. Подключить полноценную карту с группировкой трека по chunk/session/day и расчетом стоянок.
6. Добавить integration tests для register -> upload chunks -> bootstrap -> admin detail.
7. Проверить Android foreground/background runtime на реальном устройстве: boot restore, permission resume, Health Connect cadence, update notification.
