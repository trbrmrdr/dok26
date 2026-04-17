# 02. Локальное хранение

## Что уже есть

Сейчас локальное хранение минимальное:

- `LocalCacheService`
- `SharedPreferences`
- один ключ `watch_guard.snapshot.v1`

Там сохраняется сериализованный `AppSnapshot`.

Это подходит для:

- форм
- выбранного устройства
- демо-данных
- настроек

## Чего не хватает

Для реального мобильного потока этого недостаточно.

Нужна отдельная локальная БД для:

- очереди vitals
- очереди location
- статусов sync
- служебных событий приложения
- хранения последних подтверждённых snapshot

## Минимальная мобильная БД

Для MVP достаточно `SQLite`.

Практично держать так:

- `SharedPreferences` — prefs и флаги UI
- `SQLite` — очередь и служебные данные

## Минимальные локальные таблицы

### `local_devices`

- `device_id`
- `phone_id`
- `user_id`
- `vendor`
- `model`
- `source_type`
- `status`
- `last_seen_at`

### `vital_samples_queue`

- `id`
- `phone_id`
- `user_id`
- `device_id`
- `metric_type`
- `measured_at`
- `recorded_at_phone`
- `value_num`
- `unit`
- `source_layer`
- `server_status`

### `location_samples_queue`

- `id`
- `phone_id`
- `user_id`
- `device_id`
- `measured_at`
- `latitude`
- `longitude`
- `accuracy_m`
- `source_layer`
- `server_status`

### `sync_state`

- `scope`
- `device_id`
- `last_success_at`
- `last_attempt_at`
- `last_error`
- `cursor`

### `runtime_events`

- `id`
- `event_type`
- `created_at`
- `payload_json`

## Политика очистки

После `ack` от сервера:

- строку из очереди удаляем;
- в телефоне оставляем только последний подтверждённый snapshot;
- для debug/admin можно хранить короткий хвост последних записей.

Цель:

- не раздувать локальную БД;
- не дублировать историю, если сервер уже её принял.

