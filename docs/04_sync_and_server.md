# 04. Sync и сервер

Статус: `paused as active scope`

Этот файл сейчас оставляем как reference на следующий этап.
До разморозки серверного контура он не считается blocker'ом для локального Android MVP.

## Что уже есть

Сейчас сетевой слой очень маленький:

- `ServerService.boot()`
- `ServerService.syncWard()`
- `ServerService.sendSos()`
- `SyncCoordinator.syncWard()`

Это пока mock orchestration, но направление правильное:

- получить данные из адаптера;
- обновить локальную модель;
- отправить snapshot на сервер.

## Что должно стать для MVP

Нужен поток:

`collector -> local db -> outbox -> server -> ack -> cleanup`

## Минимальные сервисы

### `SampleIngestService`

Принимает raw payload от collector и:

- нормализует;
- сохраняет в локальную БД;
- обновляет быстрый UI snapshot.

### `OutboxService`

Читает неотправленные записи и:

- группирует их по типу;
- отправляет на сервер;
- после ответа сервера переводит их в `uploaded`;
- позже отдельной cleanup-policy удаляет старые локальные записи.

### `ServerApiService`

Делает только HTTP:

- `register device`
- `push vitals batch`
- `push location batch`
- `push app event`
- `push sos`

### `SyncSchedulerService`

Решает, когда что отправлять:

- сразу при новых данных;
- по таймеру;
- после reconnect;
- после reboot.

## Политика отправки

Для MVP:

- новый vital sample -> попытка отправки сразу;
- новая GPS-точка -> попытка отправки сразу;
- если сети нет -> запись остаётся в очереди;
- после `ack` запись получает состояние `uploaded`, но не удаляется сразу;
- локально на dev-этапе сохраняется trail для проверки;
- cleanup старых `uploaded` записей добавляется позже, отдельно от самого `ack`.

## Что не надо делать сейчас

- тяжёлый offline-first event sourcing;
- сложные брокеры;
- миллион REST routes.

Достаточно маленького outbox и компактных batch routes.
