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

## Рабочий анализ 2026-05-01

Текущий `DeviceDetail` уже содержит часть диагностического инструмента: scope `single/linked/owner`, фильтры по device/app/package/status, GPS chunks, health chart, карту, runtime log chunks и snapshots. Главные разрывы для этой задачи:

- runtime logs читаются как chunks, а не как развёрнутые events;
- единый `from/to` есть только на уровне UI и не всегда участвует в серверных запросах;
- health samples, runtime events и snapshots не представлены как равноправные таблицы выделения;
- selection source фактически GPS-only, поэтому health-first/logs-first/snapshots-first сценарии не закрыты;
- нет одного read endpoint `diagnostic-window`, который возвращает все потоки для одного временного окна.

Граница текущей реализации:

- добавить admin API `runtime-events` и `diagnostic-window` без изменения схемы БД;
- сохранить существующий device detail screen и встроить diagnostic tool в него;
- не менять ingest/mobile outbox в этом контексте;
- учитывать уже существующие изменения в соседних файлах и не перетирать работу других контекстов.

Проверки:

- `npm run type-check` и `npm run build` в `server/runtime`;
- `npm run type-check` и `npm run build` в `server/admin_panel`.

## Реализация 2026-05-01

Сделано:

- сервер расширяет нормализацию runtime events и сохраняет диагностические поля `tags`, `operation`, `stage`, `result`, `durationMs`, adapter/package/timing ids, `error`, `stackTrace`;
- `summary` runtime chunk теперь содержит `scopes`, `tags`, `operations`, `firstEventAt`, `lastEventAt`;
- добавлен `GET /admin-api/devices/:deviceId/runtime-events` с построчным разворачиванием `runtime_log_chunks.events`, pagination headers и фильтрами `from/to`, `level`, `eventScope`/`scopeFilter`, `tag`, `text`, `operation`, `stage`, `result`, `appVersion`, `packageName`, `sourceDeviceId`;
- добавлен `GET /admin-api/devices/:deviceId/diagnostic-window`, который одним ответом возвращает `locationChunks`, `locationPoints`, `healthSamples`, `runtimeEvents`, `snapshots`, scope devices и counts;
- в `DeviceDetail` встроен блок `Diagnostic window` с общими `from/to`, log-фильтрами, переключателем `Map/Timeline`, табами GPS coordinates/GPS chunks/Health samples/Runtime events/Snapshots;
- выделение строк поддерживает plain click, Ctrl/Cmd-click toggle и Shift-click range; новая активная таблица сбрасывает старый selection source; таблицы защищены от текстового выделения при Shift-click;
- выбранный диапазон подсвечивает остальные таблицы, карту и timeline; inspector показывает summary, raw JSON выбранных строк и ближайшие health/log/snapshot.

Ограничения:

- отдельные endpoint-ы `location-points` и `health-samples` не добавлялись, потому что UI уже использует агрегирующий `diagnostic-window`;
- старые секции device detail больше не нужны после появления `Diagnostic window`.

Проверено:

- `server/runtime`: `npm run type-check`, `npm run build`;
- `server/admin_panel`: `npm run type-check`, `npm run build`;
- Vite build проходит с существующим warning о размере основного chunk-а.

## Cleanup 2026-05-01

Решение: `Diagnostic window` стал главным рабочим модулем на device detail. Старые дублирующие блоки удалены из `DeviceDetail`:

- старый нижний `GPS map`;
- старые отдельные `Location chunks`, `Health chunks`, `Runtime logs`, `Snapshots`;
- старые графики вне diagnostic window;
- `Runtime policy` editor и raw policy JSON;
- общий raw JSON device detail.
- отдельные sidebar resources для `location_chunks`, `health_chunks`, `device_snapshots`, `runtime_log_chunks`, `device_map_latest`, `device_diagnostics_latest`.

Оставлены:

- заголовок устройства;
- `Data scope` и фильтры device/app/package/status;
- компактный `Device` summary;
- новый `Diagnostic window` с графиками, табами, выделением и inspector.

### DeviceDetail module split

`DeviceDetail.tsx` больше не хранит всю реализацию экрана в одном файле. Код разнесён по `server/admin_panel/src/components/device-detail/`:

- `types.ts` - общие типы device detail;
- `utils.ts` - форматирование, query builder и helpers для списков devices;
- `useAdminFetch.ts` - общий fetch hook для admin API;
- `useDeviceFilters.ts` - состояние scope-фильтров и derived query;
- `Section.tsx` - общий каркас секции;
- `DeviceSummary.tsx` - компактная карточка устройства;
- `DataScopeSection.tsx` - scope/device/app/package/status controls.

### Phone configuration correction

Уточнение: управление конфигурацией телефона нужно оставить. Удалять требовалось только raw JSON отображение policy/config.

Сделано:

- возвращена секция `Phone configuration` между `Device` и `Diagnostic window`;
- конфигуратор вынесен в `server/admin_panel/src/components/device-config/`;
- raw JSON policy не показывается;
- UI показывает `Current server config`;
- при изменениях формы появляется `Unsaved changes` и отдельный `Draft to save`;
- `Save configuration` активна только когда draft отличается от сохранённого конфига;
- `Reset to current` возвращает форму к последнему серверному конфигу;
- presets меняют только draft и не активируются на телефоне до сохранения.

### Admin table navigation correction

Уточнение: сырые diagnostic storage таблицы не должны занимать основную навигацию, но рабочие read-model таблицы нужны для диагностики списка устройств.

Сделано:

- в sidebar возвращена таблица `device_diagnostics_latest` как `Diagnostics Latest`;
- в sidebar возвращена таблица `device_map_latest` как `Latest Location`;
- `location_chunks`, `health_chunks`, `runtime_log_chunks` и `device_snapshots` остаются скрытыми из основной навигации;
- экран устройства не менялся в этом шаге.

### Admin navigation split and full table access

Уточнение: оператору всё же нужен полный ручной доступ к реальным таблицам, но не вперемешку с рабочим device detail.

Сделано:

- добавлен кастомный sidebar layout с разделами `Управление` и `Логи / данные`;
- в `Управление` вынесены `Devices`, `Users`, `Device Keys`, `Sync Cursors`;
- в `Логи / данные` возвращены все разрешённые diagnostic/storage таблицы: `Location Chunks`, `Health Chunks`, `Runtime Log Chunks`, `Device Snapshots`, `Diagnostics Latest`, `Latest Location`;
- `Devices` остаётся точкой входа в новый device detail editor/diagnostic screen;
- общий `AutoResource` сохраняет выбор колонок, фильтры, сортировку, export, create/edit/delete для writable таблиц;
- для всех generic таблиц добавлен общий фильтр `Search`, который ищет по обычным не-JSON колонкам;
- read-model таблицы `device_diagnostics_latest` и `device_map_latest` остаются read-only.
