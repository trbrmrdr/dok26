# 09. Что сделано и что дальше

## Уже сделано

### UI

- Flutter shell
- базовый `BaseScreen`
- основные экраны
- device lab
- monitor
- settings / profile

### State

- `AppController`
- `AppSnapshot`
- сохранение через `SharedPreferences`

### Devices

- 3 источника данных как адаптеры
- verified профиль `Haylou RT / LS05s`
- documented профиль `Redmi Watch 5`
- подсказки по sync прямо в UI

### Sync

- `SyncCoordinator`
- mock `ServerService`
- ручной sync из UI

## Не сделано

- реальная локальная БД
- реальные collector'ы
- параллельная работа L1 + L2 + L3
- реальная очередь отправки
- очистка локальных данных после server ack
- реальные native notifications
- реальный boot restore

## Следующий этап разработки

### Шаг 1

Вынести из `AppSnapshot` в отдельную модель:

- device runtime
- sync runtime
- notification prefs

### Шаг 2

Добавить локальную БД и таблицы:

- devices
- vital queue
- location queue
- sync state
- app events

### Шаг 3

Добавить сервисы:

- `CollectorSupervisor`
- `SampleIngestService`
- `OutboxService`
- `BackgroundSyncService`
- `NotificationPolicyService`

### Шаг 4

Реализовать Android-first:

- Health Connect
- BLE/vendor bridge
- reboot start
- local notifications

### Шаг 5

После этого уже проектировать:

- SQL-схему сервера
- REST routes
- связи пользователей
- историю по нескольким телефонам и нескольким часам

