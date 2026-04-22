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
- `gps_interval_minutes`
- `gps_accuracy_target_m`
- `gps_retry_poor_accuracy_minutes`
- `gps_min_distance_m`
- `notify_new_data`
- `notify_upload_success`
- `notify_manual_sync_needed`
- `notify_app_restarted_dev`

UI этого лежит в:

- `ProfileScreen`
- `SettingsScreen`

## Что ещё нужно довести

Сами поля уже добавлены в `AppSettings` и редактируются в UI.

Не хватает не полей, а их реального применения:

- GPS auto-policy по интервалу и retry;
- local notifications по этим флагам;
- background/reboot поведение;
- привязка stale/manual sync к реальным данным, а не к mock flow.

## Permission Center

Для Android MVP правила такие:

- при первом запуске приложение само открывает отдельный `Permission Center`;
- это не часть обычного screen layout, а отдельный модуль/окно поверх UI;
- в первом показе даём полный список доступов, зачем они нужны и что сломается без них;
- в списке видно реальный статус каждого доступа;
- нажатие по строке или checkbox запускает реальное действие: запрос разрешения или переход в системные настройки;
- если окно уже показывали и обязательные доступы всё ещё не выданы, на старте показываем только короткое предупреждение и кнопку открыть полный `Permission Center`;
- короткое предупреждение не должно блокировать приложение и не должно перегружать интерфейс.

## Правило хранения

- `SQLite` используем только для длинных локальных данных: GPS, vitals часов и watch/device samples;
- `SharedPreferences` используем для всего остального: onboarding, flags, settings, active device, permission lifecycle, UI/runtime summary.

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
