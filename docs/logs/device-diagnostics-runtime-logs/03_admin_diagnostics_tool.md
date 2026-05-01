# Контекст 3: админская диагностическая утилита

Дата: 2026-04-30

## Цель

Сделать в админке инструмент, который помогает читать данные одного девайса как единую временную историю:

- GPS координаты и chunks;
- health layer samples;
- device snapshots;
- runtime log events.

Главная задача UI - быстро понять, что происходило в выбранный период и как события разных слоёв пересекались между собой.

## Базовый экран

Верхний фильтр:

- `from`
- `to`
- scope: `single`, `linked`, `owner`
- device record
- app version
- package
- status
- log level
- log scope
- log tags
- text search

Фильтр загружает все потоки в одном временном окне.

## Выделение строк

Выделение может начинаться из любой таблицы:

- GPS coordinates;
- GPS chunks;
- health samples;
- runtime events;
- snapshots.

Правила:

- Ctrl/Cmd-click добавляет или убирает строки;
- Shift-click выделяет диапазон;
- при кликах не должно выделяться текстовое содержимое страницы;
- новая активная таблица сбрасывает старое selection source;
- активное выделение задаёт временной диапазон;
- этот диапазон подсвечивается во всех остальных таблицах, на карте и на графиках.

## GPS-first сценарий

Пользователь выбирает GPS координаты или GPS chunks.

После выбора:

- карта показывает выбранные точки/отрезки;
- GPS tab показывает выбранные строки;
- health tab подсвечивает health samples из того же времени;
- health chart показывает значения рядом с выбранными координатами;
- runtime logs tab показывает события из этого окна;
- snapshots tab показывает ближайшие state snapshots.

## Health-first сценарий

Пользователь выбирает health samples.

После выбора:

- GPS таблица и карта подсвечивают координаты в том же временном окне;
- график показывает selected health range;
- logs показывают `health_layer`, `health_connect`, `permissions`, `upload`, `network`;
- snapshots показывают Health Connect / permission state на тот момент.

## Logs-first сценарий

Пользователь фильтрует и выделяет runtime events.

Фильтры:

- `level`
- `scope`
- `tags`
- text search;
- `operation`
- `stage`
- `result`

После выбора:

- GPS/health/snapshots подсвечиваются по времени выбранных событий;
- можно увидеть, были ли рядом координаты, health samples, permission changes, upload errors;
- события группируются по scope/tag.

Группы логов:

- GPS: `gps`, `location`, `accuracy`, `provider`, `collector`
- Health layer: `health_layer`, `health_connect`, `watch`, `ble`, `zepp`, `vendor_sdk`
- Permissions: `permissions`, `android.health_connect`, `android.location`, `android.bluetooth`, `notifications`
- Upload: `upload`, `network`, `chunk`, `sync_cursor`
- Runtime: `background`, `foreground_service`, `boot`, `resume`, `policy`, `app_update`

## Карта и timeline

Нужно два режима просмотра:

- карта GPS-точек и треков;
- общий timeline/graph.

На timeline должны быть:

- GPS points/chunks по времени;
- health values по времени;
- log density / error markers;
- snapshot markers.

Карта отображает GPS-геометрию. Health/log/snapshot данные привязываются к карте через время, а не через геометрию.

## Табличная структура

Предложенная структура:

- верхний блок фильтров;
- переключатель map/timeline;
- основная область с tabs:
  - GPS coordinates;
  - GPS chunks;
  - Health samples;
  - Runtime events;
  - Snapshots;
- инспектор выбранного диапазона:
  - summary;
  - raw JSON;
  - nearest health to GPS;
  - nearest logs to GPS/health;
  - nearest snapshot.

## Что нужно от сервера

Для нормальной работы UI нужны endpoints:

- `GET /admin-api/devices/:deviceId/location-points`
- `GET /admin-api/devices/:deviceId/health-samples`
- `GET /admin-api/devices/:deviceId/runtime-events`
- `GET /admin-api/devices/:deviceId/snapshots`
- `GET /admin-api/devices/:deviceId/diagnostic-window`

Пока нет `diagnostic-window`, UI может использовать несколько отдельных запросов, но финальная версия должна стремиться к одному серверному окну.

## Acceptance criteria

- Можно выбрать общий `from/to` и увидеть GPS, health, logs, snapshots.
- Можно выделять строки Ctrl/Cmd и Shift.
- Выделение из одной таблицы подсвечивает остальные.
- Карта показывает выбранные GPS-точки.
- Health chart показывает выбранный временной диапазон.
- Runtime events видны построчно, а не только chunks.
- Логи фильтруются по level/scope/tags/context.
- Raw JSON выбранного события/chunk/snapshot доступен без копания в generic CRUD.

