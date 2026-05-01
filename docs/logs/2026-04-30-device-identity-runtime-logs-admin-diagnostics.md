# Device identity, full device logs, admin diagnostics

Дата: 2026-04-30

Статус: исходная рабочая фиксация после изучения сервера, SQL, Flutter upload, локального хранилища и текущей админки.

Актуальная разбивка этой задачи по отдельным контекстам перенесена в папку:

`docs/logs/device-diagnostics-runtime-logs/`

Основные файлы:

- `00_overview.md` - общая постановка и разделение контекстов.
- `01_mobile_runtime_logs_outbox.md` - телефонный log outbox, отправка чанками, сохранение локального отображения логов.
- `02_server_runtime_logs_ingest.md` - серверный ingest, хранение и read API для runtime events.
- `03_admin_diagnostics_tool.md` - будущая диагностическая утилита в админке.

## Зачем этот файл

Нужно зафиксировать следующую большую линию разработки:

1. Правильно разделить стабильную идентичность девайса и диагностические параметры билда.
2. Начать хранить полный девайсовый лог и отправлять его на сервер чанками.
3. Спроектировать админскую диагностическую утилиту, где GPS, health layer, snapshots и runtime logs читаются как одна временная история.

Server audit events пока не входят в ближайшую задачу. Серверные rejected ingest/auth/rate-limit события можно будет вынести отдельно позже.

## Текущая модель в коде

### Серверная БД

Основные таблицы уже есть:

- `devices` - карточка источника данных: телефон, watch, health layer, vendor bridge.
- `device_keys` - per-device upload key; сервер хранит только prefix и sha256.
- `location_chunks` - GPS-точки пачками до 30 points.
- `health_chunks` - health samples пачками до 30 samples.
- `device_snapshots` - девайсовый диагностический state-log/snapshot на конкретный момент.
- `runtime_log_chunks` - runtime/device logs пачками до 30 events.
- `sync_cursors` - последний принятый cursor/chunk по потокам `location`, `health`, `runtime_logs`, `device_state`.

Серверная таблица `runtime_log_chunks` уже подходит для полного лог-потока без переделки основной схемы: сами события лежат в JSONB `events`, а быстрые поля `event_count`, `max_level`, `scopes`, `recorded_start_at`, `recorded_end_at` помогают фильтровать чанки.

### Flutter upload

Сейчас upload уже отправляет:

- GPS -> `/mobile/location/chunks`
- health -> `/mobile/health/chunks`
- device snapshots -> `/mobile/snapshots`
- runtime logs -> `/mobile/runtime/log-chunks`

GPS, health и device state лежат в локальной SQLite-очереди.

Runtime logs сейчас лежат в `SharedPreferences` и сохраняются выборочно. Это слабое место для полной диагностики: надо перевести runtime logs в такую же локальную outbox-модель, как GPS/health/state.

### Админка

Уже есть device detail screen:

- scope: `single`, `linked`, `owner`
- фильтр по device record, app version, package, status
- GPS chunks, health chart, location map, runtime log chunks, snapshots

Но runtime logs пока видны как строки chunks, а не как развёрнутая лента событий. Для диагностики нужен отдельный экран/режим, который разворачивает `runtime_log_chunks.events` в события и синхронно подсвечивает GPS, health, snapshots и logs по одному временному выделению.

## Правило identity

Фиксируем правило:

`stable_device_key` должен обозначать конкретный девайс/установку в нашей системе и не должен зависеть от версии приложения, build number, app version или текущего состояния runtime.

Все остальные поля - только диагностический довесок:

- `app_version`
- `package_name`
- `vendor`
- `model`
- `os_version`
- `device_kind`
- `platform`
- `capabilities`
- `permission_state`
- `meta`

Они нужны, чтобы понимать, откуда пришла информация, но не должны сами создавать новое устройство при обычном обновлении приложения.

Практическое правило для ближайшей реализации:

- обычное обновление APK должно сохранять тот же `stable_device_key`;
- stale server registration может очищать `serverDeviceId`, но не должен очищать стабильную локальную identity;
- `appVersion` и `packageName` остаются фильтрами в админке;
- если debug/release или переустановка создают разные локальные хранилища, админка должна уметь связать такие записи через `linked` scope;
- если нужен именно физический телефон через переустановки, нужно добавить privacy-safe `clientDeviceId`/`physicalDeviceHash` из native Android identity, хранить только hash/mix и не показывать сырой ID.

## Device snapshot

Фиксируем термин для проекта:

`device_snapshots` - это девайсовый диагностический state-log на момент времени.

Это не текстовый runtime log и не серверный audit log. Это структурированный снимок состояния девайса, который должен помогать понять, в каком состоянии были:

- runtime/background service;
- permission layer;
- Health Connect / health layer;
- GPS/location layer;
- upload/server policy;
- активный watch/vendor adapter;
- app/build/package/runtime identity.

Текущую серверную таблицу можно оставить. У неё уже есть универсальные JSONB-поля:

- `runtime_state`
- `permission_state`
- `health_connect_state`
- `location_state`
- `app_state`
- `raw`

Ближайшее изменение должно быть на стороне Flutter payload: класть туда полный `PlatformRuntimeSnapshot` и важные поля слоёв, а не минимальный `selectedAdapterId`.

## Полные runtime logs

Цель: на сервер должны уходить полные девайсовые логи всех важных слоёв, с датами и структурой, чтобы в админке можно было понять весь путь операции.

Логи должны покрывать:

- `gps`
- `health_layer`
- `health_connect`
- `watch`
- `ble`
- `permissions`
- `upload`
- `network`
- `background`
- `storage`
- `server_policy`
- `app_update`
- `runtime`

Каждое событие должно иметь минимальный универсальный формат:

```json
{
  "t": "2026-04-30T10:00:00.000Z",
  "level": "debug|info|warn|error|fatal",
  "scope": "gps|health_layer|permissions|upload|...",
  "message": "human readable event",
  "tags": ["gps", "collector", "permission"],
  "context": {
    "operation": "collect_health",
    "stage": "start|success|failed|skipped",
    "result": "ok|empty|partial|error",
    "durationMs": 120,
    "adapterId": "health_connect",
    "sourcePackageName": "com.google.android.apps.healthdata",
    "localRecordId": "local row id",
    "chunkKey": "runtime:...",
    "snapshotKey": "device-...",
    "error": "short error",
    "stackTrace": "optional stack"
  }
}
```

Серверную таблицу `runtime_log_chunks` можно не менять: события уже лежат в JSONB. Нужно только расширить нормализацию сервера, чтобы он не выкидывал `tags`, `operation`, `stage`, `result` и другие поля, если клиент их прислал.

### Локальное хранение логов

Нужно заменить текущий `SharedPreferences` pending-store на SQLite outbox:

`runtime_log_samples`

Предлагаемые поля локальной таблицы:

- `id`
- `recorded_at_iso`
- `scope`
- `level`
- `message`
- `tags_json`
- `context_json`
- `upload_state`
- `created_at_iso`

Правила:

- сохранять все важные события, а не только ошибки;
- не сохранять бесконечные heartbeat/skipped-события без throttling;
- лимитировать локальный хвост, например по количеству строк или времени;
- отправлять пачками до 30 events;
- после успешного upload помечать строки `uploaded`;
- при ошибке оставлять `queued`;
- секреты и ключи редактировать до сохранения/отправки.

## Админская диагностическая утилита

Это отдельная большая задача после identity и полного лог-потока.

Цель: выбрать временной отрезок и увидеть, как GPS, health layer, snapshots и runtime logs пересекаются между собой.

### Главный фильтр

Вверху общий фильтр:

- `from`
- `to`
- scope: `single`, `linked`, `owner`
- device record
- app version
- package
- status
- tags/scopes для логов

Фильтр загружает данные из всех потоков в одном временном окне.

### Выделение строк

Выделение может начинаться из любой основной таблицы:

- GPS coordinates/chunks;
- health samples;
- runtime events;
- snapshots.

Правило:

- Ctrl/Cmd-click добавляет или убирает строки из выделения.
- Shift-click выделяет диапазон.
- При выделении не должно выделяться текстовое содержимое страницы.
- Новое выделение в другой таблице сбрасывает старое активное выделение и становится главным selection source.
- Активное выделение задаёт временной диапазон и список selected ids.
- Этот диапазон распространяется на остальные таблицы, графики и карту.

### GPS-first сценарий

Пользователь выбирает GPS-координаты или GPS chunks от даты до даты.

После выбора:

- на карте показываются выбранные точки/отрезки;
- в GPS tab видны выбранные координаты;
- в health tab подсвечиваются samples, которые попали в тот же временной диапазон;
- на health chart видно, какие health значения пришли рядом с выбранными координатами;
- в logs tab видны события, которые произошли в этом же окне;
- snapshots tab показывает state-log ближайших состояний девайса.

### Health-first сценарий

Пользователь выбирает health samples.

После выбора:

- GPS таблица и карта подсвечивают координаты в этом же временном окне;
- график показывает выбранный health range;
- logs показывают события health layer / Health Connect / permissions / upload рядом с выбранными samples;
- snapshots показывают состояние Health Connect и permission layer на тот момент.

### Logs-first сценарий

Пользователь фильтрует runtime events по:

- time range;
- `level`;
- `scope`;
- `tags`;
- text search;
- operation/stage/result из `context`.

После выбора событий:

- GPS/health/snapshots подсвечиваются по времени выбранных логов;
- можно понять, были ли рядом координаты, health samples, permission changes, upload errors;
- логи должны визуально группироваться по scope/tag.

Пример групп:

- GPS: `gps`, `location`, `accuracy`, `provider`, `collector`
- Health layer: `health_layer`, `health_connect`, `watch`, `ble`, `zepp`, `vendor_sdk`
- Permissions: `permissions`, `android.health_connect`, `android.location`, `android.bluetooth`, `notifications`
- Upload: `upload`, `network`, `chunk`, `sync_cursor`
- Runtime: `background`, `foreground_service`, `boot`, `resume`, `policy`, `app_update`

### Карта и график

Нужно уметь переключать режим просмотра:

- карта GPS-точек и треков;
- общий timeline/graph, где видны GPS, health и плотность логов.

На одном графике должны быть:

- GPS points/chunks по времени;
- health values по времени;
- log density / error markers;
- snapshot markers.

Карта показывает именно GPS-геометрию, а health/log/snapshot данные привязываются к ней временем.

### Табличная структура

Предложенная структура UI:

- верхний блок фильтров;
- блок выбора режима: map / timeline;
- основная таблица с вкладками:
  - GPS coordinates;
  - GPS chunks;
  - Health samples;
  - Runtime events;
  - Snapshots;
- нижний/боковой инспектор selected range:
  - summary;
  - raw JSON;
  - nearest health to GPS;
  - nearest logs to GPS/health;
  - nearest snapshot.

## Серверные API для админки

Нужны endpoints, которые отдают не только chunks, но и развёрнутые events/samples/points:

- `GET /admin-api/devices/:deviceId/location-points`
- `GET /admin-api/devices/:deviceId/health-samples`
- `GET /admin-api/devices/:deviceId/runtime-events`
- `GET /admin-api/devices/:deviceId/snapshots`
- `GET /admin-api/devices/:deviceId/diagnostic-window`

`diagnostic-window` может вернуть сразу несколько массивов для одного окна:

- `locationPoints`
- `locationChunks`
- `healthSamples`
- `runtimeEvents`
- `snapshots`
- `devices`

Это снизит рассинхрон UI и позволит быстро строить общую timeline-картину.

## Очередность реализации

### Задача 1. Stable key и device identity

Цель: исключить зависимость identity от app/build version.

Сделать:

- проверить, что stale registration reset не очищает stable identity;
- явно зафиксировать в коде, что `appVersion/packageName` не участвуют в `stable_device_key`;
- добавить/сохранить диагностический physical/link key в `clientDeviceId` или `meta`, если нужен мост между debug/release/reinstall;
- в админке показывать app version/package только как фильтры и source labels;
- оставить `linked` scope как рабочий способ смотреть данные одного физического телефона при дублях.

### Задача 2. Полные runtime logs

Цель: весь девайсовый лог уходит на сервер чанками и читается по времени.

Сделать:

- добавить локальную SQLite-таблицу `runtime_log_samples`;
- расширить `RuntimeLogRecord` полями `tags`, `context`, `createdAtIso`, возможно `operation/stage/result`;
- научить `AppDebugConsole.log` и `AppDebugConsole.network` писать в runtime log store через безопасный redaction;
- убрать текущую выборочную persist-логику или заменить её на throttling;
- отправлять runtime logs через текущий `/mobile/runtime/log-chunks`;
- расширить серверную нормализацию `runtime_log_chunks`, чтобы сохранялись tags/context без потери;
- добавить admin endpoint для развёрнутых runtime events.

### Задача 3. Диагностическая админ-утилита

Цель: быстро анализировать проблемный временной участок.

Сделать:

- общий фильтр `from/to`;
- выбор scope/device/app version/package;
- selection model с Ctrl/Cmd и Shift;
- синхронное выделение GPS/health/logs/snapshots;
- карту GPS по выбранным точкам;
- timeline/graph по GPS, health, logs, snapshots;
- таблицу runtime events с фильтрами по level/scope/tags/context;
- raw JSON inspector для выбранного события/chunk/snapshot.

## Не делать сейчас

- Не добавлять server audit events в эту итерацию.
- Не переделывать серверную chunk-схему без необходимости.
- Не хранить каждую GPS-точку отдельной серверной строкой.
- Не смешивать app version с identity.
- Не строить финальный дизайн админки до того, как появятся полные runtime events.
