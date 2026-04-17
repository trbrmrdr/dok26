# 01. Задача: shell, навигация, state и snapshot

## Цель задачи

Собрать и удержать простой, управляемый shell приложения, в котором:

- UI одинаково живёт на `Flutter`, `web-app` и позже на `server` как read-only dashboard;
- состояние не размазано по экранам;
- snapshot переживает перезапуск;
- переход к более сложной архитектуре не ломает текущий UI.

---

## Что уже есть

### Flutter

Файлы:

- `app/lib/main.dart`
- `app/lib/core/state/app_scope.dart`
- `app/lib/core/state/app_controller.dart`
- `app/lib/core/models/app_snapshot.dart`
- `app/lib/features/screens/app_root.dart`
- `app/lib/features/base/base_screen.dart`

Сейчас уже реализовано:

- единая точка входа через `main.dart`;
- один `AppController` как facade для UI;
- `AppScope` для доступа к controller по дереву;
- `AppRoot` с простым стеком маршрутов;
- `BaseScreen` с общим mobile shell;
- `AppSnapshot` как единая сериализуемая модель состояния;
- snapshot переживает перезапуск через локальный кэш.

Что хорошо:

- мало классов;
- понятно, где менять поведение;
- удобно для быстрой итерации по дизайну и flow.

### web-app / Preview

Файлы:

- `Preview/src/*`
- `Preview/scripts/*`
- `Preview/dist/*`

Сейчас роль web-app:

- reference-верстка;
- визуальный ориентир;
- быстрый просмотр flow;
- источник по layout и UX, но не по runtime state.

Что уже есть:

- reference UI;
- сборка webpack;
- локальный статический preview.

Чего нет:

- общего state-контейнера с Flutter;
- серверной модели данных;
- настоящей навигационной логики приложения.

### Server

Файлы:

- `server/03_server_db_mvp.md`
- `server/schema.watch_guard_mvp.sql`
- `server/server_mvp_rules.md`

Сейчас на стороне server:

- только описание БД и rules;
- реального runtime shell или API пока нет.

Это значит:

- сервер ещё не задаёт контракт маршрутов для UI;
- текущий shell живёт полностью на стороне Flutter.

---

## Что осталось

### Flutter

- разделить `AppSnapshot` на `prefs`, `runtime`, `ui summary`;
- не держать в одном snapshot и формы, и runtime sync, и очередь данных;
- убрать лишнюю доменную логику из экранов в сервисы;
- подготовить state к нескольким телефонам и нескольким часам.

### web-app / Preview

- зафиксировать, что web-app не источник state, а только UI reference;
- позже перевести web из reference в server-backed dashboard;
- не дублировать логику Flutter в `Preview`.

### Server

- позже отдать минимальные summary endpoint'ы под web;
- отделить mobile shell от серверного read-model.

---

## Правила работы с этой задачей

### Flutter

- shell должен остаться компактным;
- `AppController` пока можно сохранить как facade;
- новые runtime-модули не должны напрямую читаться из UI;
- экраны должны читать только подготовленные модели.

### web-app / Preview

- не переносить туда мобильную бизнес-логику;
- использовать как reference и как будущий dashboard-клиент.

### Server

- не тянуть серверную модель внутрь Flutter-экранов;
- держать контракты компактными и transport-neutral.

---

## План следующего этапа

### Шаг 1

Вынести из `AppSnapshot` в отдельные модели:

- `AppPrefsState`
- `DeviceRuntimeState`
- `UiSummaryState`

### Шаг 2

Оставить `AppController` как orchestrator:

- без хранения тяжёлых очередей;
- без прямой DB-логики;
- без сетевого слоя внутри экранов.

### Шаг 3

Подготовить web-app к чтению серверного summary:

- без device pairing;
- без local collectors;
- только просмотр состояния.

### Шаг 4

После этого уже привязывать:

- локальную БД;
- queue/outbox;
- несколько активных collector-слоёв.

---

## Прогон и проверка

Для этой задачи shell/state должны проходить:

- `flutter analyze`
- `flutter test`
- `flutter build web`

Примечание:

- для `Preview` отдельный runtime-прогон в этой задаче не обязателен;
- для `server` пока проверяются только docs/rules, не процесс.

