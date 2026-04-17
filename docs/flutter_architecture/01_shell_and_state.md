# 01. Shell и state

## Текущие файлы

- `app/lib/main.dart`
- `app/lib/core/state/app_scope.dart`
- `app/lib/core/state/app_controller.dart`
- `app/lib/core/models/app_snapshot.dart`
- `app/lib/features/screens/app_root.dart`
- `app/lib/features/base/base_screen.dart`

## Что уже сделано

Сейчас приложение работает как один Flutter shell:

- `main.dart` поднимает `AppController`
- `AppScope` раздаёт controller вниз по дереву
- `AppRoot` управляет простым стеком экранов
- `BaseScreen` даёт общий layout, header и нижнюю навигацию
- `AppSnapshot` хранит весь UI state в одной модели

Это хорошо для прототипа:

- один источник правды;
- мало moving parts;
- легко переживает перезапуск.

## Ограничение текущего состояния

Сейчас `AppSnapshot` хранит сразу всё:

- формы
- настройки
- список людей
- права
- выбранные часы
- binding устройства

Для MVP это начинает смешивать:

- `долгоживущие настройки`
- `оперативный runtime`
- `данные устройств`
- `данные очередей`

## Целевое разбиение state

Нужно разнести на 3 блока:

### 1. `AppPrefsState`

Хранит:

- настройки sync
- настройки GPS
- настройки уведомлений
- выбранный режим платформы

### 2. `DeviceRuntimeState`

Хранит:

- список подключённых устройств
- активный binding
- статус collector-слоёв
- статусы permissions
- время последнего sync

### 3. `UiSnapshotState`

Хранит:

- краткий summary по каждому пользователю
- последние vitals
- последнюю координату
- текущие алерты

## Что делать следующим этапом

- оставить `AppController` как facade;
- вынести работу с локальной БД и очередями из controller в сервисы;
- сделать controller тоньше: только orchestration и notify UI;
- не давать UI прямого доступа к transport и DB.

