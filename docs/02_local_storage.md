# 02. Задача: локальное хранение на телефоне

## Цель задачи

Сделать локальное хранение таким, чтобы приложение:

- не теряло последнее состояние после перезапуска;
- могло копить важные данные без разрастания;
- было готово к серверу, но не зависело от него;
- умело держать локальную очередь и API-маску даже без живого backend;
- позже очищало локальную очередь после server `ack`.

---

## Что уже есть

### Flutter

Файлы:

- `app/lib/core/services/local_cache_service.dart`
- `app/lib/core/models/app_snapshot.dart`
- `app/lib/core/services/local_database_service.dart`
- `app/lib/core/services/local_database_backend.dart`
- `app/lib/core/services/local_database_backend_io.dart`
- `app/lib/core/models/local_records.dart`
- `app/lib/core/services/runtime_store_service.dart`

Сейчас уже реализовано:

- `SharedPreferences`;
- один сериализованный `AppSnapshot`;
- отдельный `RuntimeStoreService` на своём ключе в `SharedPreferences`;
- отдельный `RuntimeStoreState` для pending queue и runtime events;
- отдельная локальная БД для `vital_samples` и `location_samples`;
- записи в SQLite уже содержат `measured_at_iso`, `received_at_iso` и `upload_state`;
- формы, настройки и UI-state переживают рестарт;
- расширенные runtime policy настройки тоже переживают рестарт;
- текущий binding устройства сохраняется.

Это уже даёт:

- быстрый прототип;
- восстановление интерфейса после перезапуска;
- очередь и debug trail уже не смешаны с `AppSnapshot`;
- в UI уже видны `queue / ack / recent events`;
- последние vitals и GPS уже переживают рестарт через SQLite;
- минимум зависимостей.

Но этого недостаточно для реального сбора данных.

### web-app / Preview

Сейчас web-app:

- не хранит мобильные данные;
- не должен быть локальной БД часов;
- не является резервной очередью sync.

Роль web:

- только просмотр данных;
- позже — чтение серверного summary.

### Server

На стороне server уже описано, что нужны:

- таблицы устройств;
- таблицы samples;
- таблицы sync state.

Phone-side БД уже появилась, но pipeline `SQLite -> outbox -> server -> ack -> cleanup` ещё не доведён.

---

## Что осталось

### Flutter

Нужно довести локальное хранение до production-потока.

Уже есть:

- `vital_samples`
- `location_samples`

Ещё нужно добавить или довести:

- `local_devices`
- `sync_state`
- `runtime_events`
- `api_client_state`

Также нужно ввести политику:

- новый sample сохраняется локально;
- из SQLite читается pending batch;
- пока нет сервера, batch идёт в stub API client;
- при наличии интернета позже отправляется сразу;
- после server `ack` получает состояние `uploaded`;
- позже cleanup-policy удаляет старые локальные записи;
- в телефоне остаётся только последний summary и короткий operational trail;
- `debug trail` как отдельный режим больше не должен быть продуктовой частью.

### web-app / Preview

- не хранить local queue;
- не имитировать мобильную БД в браузере;
- показывать только данные, пришедшие с сервера.

### Server

- быть готовым принимать маленькие batch-пакеты;
- подтверждать приём однозначным `ack`;
- не требовать от телефона бесконечного хранения истории после подтверждения.

---

## Правила работы с этой задачей

### Flutter

- `SharedPreferences` оставить только для prefs и UI-флагов;
- очередь vitals/location не хранить в snapshot;
- не тянуть SQL-логику в экраны;
- очистку после `ack` делать сервисом, а не controller'ом.
- API-клиент должен быть отдельным интерфейсом, а не частью UI-state;
- без сервера приложение всё равно должно проходить полный цикл `queue -> client stub -> local ack simulation`;
- `RuntimeStoreService` оставить только как trail, не как источник истины для upload state.

### web-app / Preview

- не плодить browser-storage под мобильный runtime;
- считать web только клиентом просмотра.

### Server

- server должен подтверждать приём каждой пачки;
- мобильное приложение должно уметь безопасно удалять локальные строки после `ack`.

---

## План следующего этапа

### Шаг 1

Довести текущую локальную БД:

- добавить чтение pending batch;
- добавить update upload state;
- добавить summary/state для `uploaded` и `queued`.

### Шаг 2

Развести хранилища:

- `SharedPreferences` для prefs;
- `SQLite` для samples и upload state;
- `RuntimeStoreService` только для operational trail.

### Шаг 3

Добавить сервисы:

- `SampleIngestService`
- `OutboxService`
- `ApiClientStateStore`

### Шаг 4

Добавить маску API-клиента:

- `ApiClientPort`
- `StubApiClient`
- модели `request / response / ack`
- локальную симуляцию успешной отправки без сервера

### Шаг 5

Внедрить политику очистки:

- `queued`
- `sending`
- `uploaded`
- `delete by cleanup policy`

### Шаг 6

Оставить в UI только:

- последний локальный summary;
- последний подтверждённый server status;
- короткий operational trail.

---

## Минимальный состав локальных данных

### Храним всегда

- настройки;
- активные устройства;
- последний summary по каждому пользователю;
- неотправленные vitals;
- неотправленные location;
- runtime events.
- состояние API-клиента и последние локальные ack.
- короткий хвост `uploaded` записей на dev-этапе.

### Не храним долго

- старые подтверждённые samples;
- лишние дубли history;
- тяжёлые debug payload'ы без флага research.

---

## Обновлено в текущей итерации

- snapshot уже разбит на `prefs / runtime / ui summary`, что упрощает следующий переход к отдельной локальной БД;
- в snapshot уже живут GPS policy settings;
- в snapshot уже живут notification policy settings;
- queue и runtime events уже вынесены в отдельный `RuntimeStoreService`;
- в `SettingsScreen` уже есть блок с pending queue, ack и recent events;
- локальная БД уже появилась и хранит vitals/location отдельно от snapshot;
- следующий шаг: довести `SQLite -> outbox -> server -> uploaded -> cleanup` и не смешивать его с runtime trail.
