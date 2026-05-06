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

Основные UI-правила:

- не добавлять пятый bottom-nav tab для логов;
- top-right app/version badge открывает app-owned окно `Логи`, а не stock Logarte dashboard;
- stock Logarte остаётся внутренним buffer/network collector, но его `Database`/`Navigation` tabs не являются пользовательским диагностическим UX;
- product screens не должны дублировать raw/log lists, если эти данные уже доступны в окне `Логи`;
- нижний левый sync/status control открывает status/update sheet, а не разворачивается длинной inline-плашкой;
- app update operations живут в status/update sheet, а не в `Профиль`;
- `Профиль` остаётся экраном настроек и системных доступов;
- Permission Center остаётся главным местом подробного permission-flow;
- вне Permission Center показываются только missing/partial/problem permissions, granted permissions не создают noise;
- продуктовые экраны используют компактные expandable sections;
- пустые data-only sections должны быть визуально muted/disabled и не должны приглашать к раскрытию;
- section нельзя помечать пустой, если внутри есть полезное действие: refresh, permission request, GPS capture, watch check.
- приложение поддерживает light/dark темы через системный режим `ThemeMode.system`;
- `MaterialApp` должен получать `theme`, `darkTheme` и не должен фиксировать приложение только в `Brightness.light`;
- размеры, radius, spacing и breakpoints остаются в `AppTokens`;
- цвета UI должны браться из контекстной палитры `AppThemeColors` через `Theme.of(context)`/`context.appColors`, а не зашиваться напрямую в новых общих виджетах;
- ручной переключатель темы не является частью текущего product flow, пока явно не принят отдельной задачей.

Отладочная информация слоя показывается там, где она помогает принять действие:

- watch/module checks -> `Часы`;
- GPS status/actions -> `GPS`;
- storage/server queue summary -> `Данные`;
- release-настройки и системные доступы -> `Профиль`;
- подробные runtime/local diagnostics -> top-right `Логи`.

## AppController

`AppController` может оставаться только transitional orchestration или тонкой UI-обвязкой. Он не должен быть главным центром runtime-логики, storage-логики, permissions, GPS, watch или notifications.

Целевое состояние: экраны работают через слои, а `AppController` не является монолитом.

## Time helper

Голый `DateTime.now()` не должен размазываться по runtime-коду. Форматирование времени, stale-check, next-run и debug-time представление должны идти через общий helper.

## Правило работы над app

Для активной задачи сначала ведётся task log в `docs/logs`. После реализации стабильные решения переносятся сюда или в соседний документ `app/docs/runtime-upload.md`.
