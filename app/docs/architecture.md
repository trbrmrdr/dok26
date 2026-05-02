# App architecture

Этот документ фиксирует стабильные правила Flutter-приложения. Активные задачи ведутся в `docs/logs`, а сюда переносятся только закреплённые решения.

## Главная модель

Приложение строится вокруг отдельных слоёв со статическими facade-классами. Один слой не обязан быть одним файлом: внутри слоя могут быть helper-классы, sub-flow и internal services.

Основные слои:

- `PermissionsLayer`
- `NotificationsLayer`
- `StorageLayer`
- `WatchLayer`
- `GpsLayer`
- `BootLayer`
- `ProfileLayer`

Каждый слой отдаёт наружу свой публичный API и не должен хранить долгоживущее runtime-состояние в статических полях.

## Границы ответственности

- UI показывает состояние, запускает permission-flow и вызывает действия слоя.
- Бизнес-логика не должна жить внутри `Widget`.
- Правила разрешений живут в `PermissionsLayer`.
- Правила GPS capture/retry/min-distance живут в `GpsLayer`.
- Правила watch scan/pair/sync/source adapters живут в `WatchLayer`.
- Правила storage/outbox живут в `StorageLayer`.
- Общий `PolicyLayer`, `ScreenSnapshotLayer` и универсальный `EventLogLayer` не вводятся.

## Runtime data core

Foreground UI и background/headless runtime должны работать через одно ядро данных.

Правила:

- один и тот же код чтения/записи должен использоваться UI и background runtime;
- GPS/watch/health логика не дублируется отдельно для UI и headless path;
- локальные данные сначала пишутся в storage/outbox;
- upload читает только pending rows;
- UI не отправляет данные на сервер напрямую в обход runtime/storage.

## Storage

`SharedPreferences` используются для настроек, active ids, lifecycle-флагов, короткого runtime state и notification marks.

`SQLite` используется для длинных локальных данных:

- `vital_samples`
- `metric_samples`
- `location_samples`
- `device_state_samples`
- `runtime_log_samples`

Новые длинные потоки должны добавляться в SQLite только если они реально нужны как история или outbox.

## UI

Главный product flow сведён к четырём табам:

- `Профиль`
- `Данные`
- `Часы`
- `GPS`

Старые экраны не развиваются дальше. Если их логика нужна, она переносится в один из четырёх основных табов.

Debug UI живёт внутри соответствующего экрана слоя:

- watch/debug -> `Часы`;
- GPS/debug -> `GPS`;
- storage/debug -> `Данные`;
- release-настройки и системные доступы -> `Профиль`.

## AppController

`AppController` может оставаться только transitional orchestration или тонкой UI-обвязкой. Он не должен быть главным центром runtime-логики, storage-логики, permissions, GPS, watch или notifications.

Целевое состояние: экраны работают через слои, а `AppController` не является монолитом.

## Time helper

Голый `DateTime.now()` не должен размазываться по runtime-коду. Форматирование времени, stale-check, next-run и debug-time представление должны идти через общий helper.

## Правило работы над app

Для активной задачи сначала ведётся task log в `docs/logs`. После реализации стабильные решения переносятся сюда или в соседний документ `app/docs/runtime-upload.md`.
