# 06. Настройки и policy

## Что уже есть

Сейчас `AppSettings` уже хранит:

- `pushEnabled`
- `telegramFallback`
- `geofenceAlerts`
- `weeklyDigest`
- `latestSyncMinutes`
- `historySyncMinutes`
- `alertsInstantly`

UI этого лежит в:

- `ProfileScreen`
- `SettingsScreen`

## Что нужно добавить

Для реальной мобильной логики не хватает ещё 7 настроек:

- `gps_interval_minutes`
- `gps_accuracy_target_m`
- `gps_retry_poor_accuracy_minutes`
- `gps_min_distance_m`
- `notify_new_data`
- `notify_upload_success`
- `notify_manual_sync_needed`
- `notify_app_restarted_dev`

## Рекомендуемая GPS-политика для MVP

Базово:

- обычный опрос: `10 минут`
- активный режим: `5 минут`
- целевая точность: `100–200 м`

Если точность хуже целевой:

- делать retry чаще;
- не писать мусорную точку в серверную историю как нормальную;
- хранить её как `low_confidence` или не отправлять вовсе.

## Правило записи GPS

В локальную БД точка попадает, если:

- есть координата;
- есть `accuracy_m`;
- точка новее предыдущей;
- точность не совсем деградировала.

## Правило по sync interval

- `latest sync` — короткий интервал для текущих vitals
- `history sync` — более редкий backfill
- `manual sync needed` — уведомление, если stale превысил порог

## Где это должно жить в UI

### `Profile`

Только уведомления и каналы.

### `Settings`

Только системные вещи:

- частоты
- GPS policy
- debug flags
- server/cache state

