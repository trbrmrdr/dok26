# 00. Общая схема

## Цель приложения

Приложение должно:

- подключать часы и телефонные источники данных;
- регулярно получать витальные и GPS-данные;
- сохранять важное локально;
- сразу отправлять новые данные на сервер при наличии сети;
- показывать текущий статус в UI;
- поднимать локальные уведомления, если нужен ручной sync или если приложение перезапустилось.

## Как устроено сейчас

Текущий Flutter-проект лежит в `app/` и уже имеет базовый shell:

- `main.dart`
- `core/`
- `features/`
- `android/`, `ios/`, `web/`

Главный поток сейчас такой:

`UI screen -> AppController -> SyncCoordinator -> ConnectorAdapter -> ServerService`

Локальное сохранение сейчас разделено:

- `AppController -> LocalCacheService -> SharedPreferences -> AppSnapshot`
- `AppController -> LocalDatabaseService -> SQLite -> vitals/location`

## Как должно стать для MVP

Главный поток данных должен быть таким:

`Collector layer -> Normalize -> Local DB -> UI snapshot -> Outbox -> Server -> Ack -> Local cleanup`

Отдельно должны жить:

- `UI shell`
- `state/snapshot`
- `local db`
- `collectors`
- `sync/outbox`
- `notifications/background`
- `platform adapters`

## Главный принцип

UI не должен читать часы напрямую.

UI должен читать только:

- локальный нормализованный snapshot;
- статус очереди отправки;
- статус подключённых устройств;
- статус разрешений и фоновых сервисов.

## Что уже есть

- Material shell и базовые экраны
- единый `AppController`
- три адаптера источников
- mock server service
- сохранение snapshot в `SharedPreferences`
- локальная SQLite-база для vitals и GPS
- device lab со статусами часов и подсказками по sync

## Что пока не реализовано

- полноценный outbox поверх локальной БД
- реальный background scheduler
- реальные push/local notifications
- реальный server API
- параллельная работа нескольких collector-слоёв одновременно
