# Сервер и база данных для MVP

## Как должен выглядеть сервер

Сервер для MVP должен быть маленьким и прямым, по стилю близким к `spi.ski`:

- компактные REST routes;
- `TEXT` id через `short_id()`;
- `snake_case`;
- минимальные `jsonb` только там, где реально нужна гибкость;
- все наблюдаемые данные нормализуются на сервере;
- сервер хранит историю, связи людей, устройства, синки и тревоги.

## Минимальные серверные модули

- `routes/health.ts`
- `routes/users.ts`
- `routes/trust-links.ts`
- `routes/devices.ts`
- `routes/sync.ts`
- `routes/alerts.ts`
- `routes/wards.ts`

## Минимальное API

### Публичное

- `GET /api/health`
- `POST /api/users/register`
- `POST /api/users/login`

### Пользователь и профиль

- `GET /api/users/profile`
- `PATCH /api/users/profile`

### Связи

- `POST /api/trust-links`
- `GET /api/trust-links`
- `PATCH /api/trust-links/:id`

### Устройства

- `POST /api/devices/register`
- `GET /api/devices`
- `PATCH /api/devices/:id`

### Синхронизация

- `POST /api/sync/vitals/batch`
- `POST /api/sync/location/batch`
- `POST /api/sync/device-state`
- `GET /api/sync/cursor/:device_id`

### Тревоги

- `POST /api/alerts/sos`
- `GET /api/alerts`
- `PATCH /api/alerts/:id/ack`

### Дашборд

- `GET /api/wards`
- `GET /api/wards/:id/summary`
- `GET /api/wards/:id/vitals`
- `GET /api/wards/:id/location`
- `GET /api/wards/:id/card`

## Модель сущностей

### 1. users

Одна таблица аккаунтов для всех ролей.

Ключевые поля:

- `id`
- `role`
- `first_name`
- `last_name`
- `display_name`
- `phone`
- `email`
- `telegram_id` optional
- `language_code`
- `status`
- `created_at`
- `updated_at`

### 2. trust_links

Связь между наблюдаемым человеком и доверенным лицом.

Ключевые поля:

- `id`
- `subject_user_id`
- `watcher_user_id`
- `relation_type`
- `can_view_vitals`
- `can_view_location`
- `can_receive_alerts`
- `can_call`
- `status`
- `created_at`
- `updated_at`

### 3. wearable_devices

Логическая запись часов, браслета или phone bridge.

Ключевые поля:

- `id`
- `owner_user_id`
- `source_type`
- `vendor`
- `model`
- `platform`
- `external_user_id`
- `external_device_id`
- `external_device_key`
- `sync_status`
- `battery_pct`
- `last_seen_at`
- `last_sync_at`
- `meta`
- `created_at`
- `updated_at`

### 4. sync_states

Хранит cursor и состояние конкретного потока синка.

- `id`
- `device_id`
- `sync_scope`
- `cursor_value`
- `last_pulled_at`
- `last_pushed_at`
- `last_success_at`
- `last_error`
- `updated_at`

### 5. sensor_samples

Нормализованная таблица всех витальных и телеметрических значений.

- `id`
- `subject_user_id`
- `device_id`
- `external_sample_id`
- `sample_type`
- `measured_at`
- `value_num`
- `value_text`
- `value_unit`
- `sample_status`
- `source_quality`
- `extra`
- `created_at`

### 6. location_samples

- `id`
- `subject_user_id`
- `device_id`
- `measured_at`
- `latitude`
- `longitude`
- `accuracy_m`
- `speed_mps`
- `altitude_m`
- `bearing_deg`
- `extra`
- `created_at`

### 7. alerts

- `id`
- `subject_user_id`
- `device_id`
- `trust_link_id`
- `alert_type`
- `severity`
- `status`
- `title`
- `message`
- `payload`
- `triggered_at`
- `acked_at`
- `acked_by_user_id`
- `created_at`
- `updated_at`

### 8. medical_cards

Минимальная карточка наблюдаемого человека.

- `id`
- `subject_user_id`
- `birth_date`
- `sex`
- `blood_type`
- `allergies`
- `diagnoses`
- `medicines`
- `doctor_name`
- `doctor_phone`
- `emergency_notes`
- `created_at`
- `updated_at`

## Минимальные связи

```mermaid
erDiagram
  users ||--o{ trust_links : "subject_user_id"
  users ||--o{ trust_links : "watcher_user_id"
  users ||--o{ wearable_devices : "owner_user_id"
  users ||--o{ sensor_samples : "subject_user_id"
  users ||--o{ location_samples : "subject_user_id"
  users ||--o{ alerts : "subject_user_id"
  users ||--|| medical_cards : "subject_user_id"
  wearable_devices ||--o{ sync_states : "device_id"
  wearable_devices ||--o{ sensor_samples : "device_id"
  wearable_devices ||--o{ location_samples : "device_id"
  wearable_devices ||--o{ alerts : "device_id"
  trust_links ||--o{ alerts : "trust_link_id"
```

## Минимальные типы sample

Для `sensor_samples.sample_type` на MVP достаточно:

- `heart_rate_bpm`
- `spo2_pct`
- `heart_rate_variability_ms`
- `steps`
- `battery_pct`
- `device_online`
- `fall_event`
- `manual_event`

## Типы тревог

- `sos`
- `high_heart_rate`
- `low_heart_rate`
- `fall_detected`
- `device_offline`
- `battery_low`
- `geofence_exit`

## Рекомендация по auth

Если хочешь опереться на текущий стек `spi.ski`, можно сохранить:

- `telegram_id` optional in `users`;
- Telegram как вторичный канал уведомлений;
- web auth отдельно, без жёсткой зависимости от Telegram.

Это даст:

- web-first продукт;
- быстрый fallback-канал уведомлений;
- минимум лишней сложности в MVP.

## Следующий шаг по серверу

1. Зафиксировать точный список из 3 моделей часов.
2. Утвердить `source_type` для каждой модели.
3. Подтвердить минимальные пороги тревог.
4. После этого уже писать реальный каркас сервера и миграцию схемы.
