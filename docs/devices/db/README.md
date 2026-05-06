# Local DB exports

Эта папка хранит локальные выгрузки серверной базы для анализа устройств без подключенного телефона.

Сырые выгрузки складывать в:

```text
docs/devices/db/local/
```

`local/` исключена из git, потому что JSON может содержать реальные GPS, health, runtime logs, snapshot data и персональные данные.

Формат выгрузки:

```text
docs/devices/db/local/<devices.id>/<from_to_scope_filter_timestamp>/
  manifest.json
  devices.json
  location_chunks.json
  gps_points.json
  health_chunks.json
  health_samples.json
  runtime_log_chunks.json
  runtime_events.json
  device_snapshots.json
```

Сначала открывать `manifest.json`. В нём есть:

- диапазон дат;
- фильтры app/package versions;
- counts по каждому слою;
- размер каждого файла;
- relative/absolute path для каждого JSON.

Базовый сценарий:

```bash
docs/devices/scripts/db_devices_list.sh --limit 20
docs/devices/scripts/db_device_counts.sh --device-id <devices.id> --last-days 2 --all-app-versions
docs/devices/scripts/db_device_export.sh --device-id <devices.id> --last-days 2 --all-app-versions
```

Для сравнения только последних версий:

```bash
docs/devices/scripts/db_device_export.sh --device-id <devices.id> --last-days 2 --latest-app-versions 2
```

Если задача про то, почему HR не доходит, сначала смотреть полный export по всем версиям за окно, потом при необходимости резать по `--latest-app-versions`, `--app-version` или `--package-name`.

Для старого режима одним большим JSON:

```bash
docs/devices/scripts/db_device_export.sh --device-id <devices.id> --last-days 2 --all-app-versions --single-file
```

## Как передавать выгрузку на анализ без раздувания контекста

В чат не нужно вставлять `runtime_events.json`, `runtime_log_chunks.json` или один большой `--single-file` export. Для следующей сессии достаточно передать:

- абсолютный путь к `manifest.json`;
- `devices.id`;
- цель анализа: например `проверить текущую версию`, `сравнить две версии`, `почему нет HR`, `почему GPS редкий`;
- если важен точный период, указать UTC-окно `from/to`.

Оптимальный порядок подготовки:

```bash
docs/devices/scripts/db_device_counts.sh --device-id <devices.id> --last-days 2 --all-app-versions
docs/devices/scripts/db_device_export.sh --device-id <devices.id> --last-days 2 --all-app-versions
```

Если задача про регрессию после обновления, сначала выгружать последние две версии:

```bash
docs/devices/scripts/db_device_export.sh --device-id <devices.id> --last-days 2 --latest-app-versions 2
```

Если задача про текущее состояние девайса, полезно дополнительно сделать свежий counts перед началом анализа:

```bash
docs/devices/scripts/db_device_counts.sh --device-id <devices.id> --last-days 2 --latest-app-versions 1
```

Корневой `get_logs.sh` сейчас является scratch-helper: он запускает counts для `00058W` и двух последних версий, но не создаёт полный split export. Для воспроизводимого анализа главным входом остаются `docs/devices/scripts/db_device_counts.sh` и `docs/devices/scripts/db_device_export.sh`.

## Что анализировать в первую очередь

Для короткого аудита не читать сырые runtime-файлы полностью. Сначала проверять:

- counts из `manifest.json`;
- `sourceSummary` по app version/package/source adapter;
- наличие `healthHrSamples` и `healthStepsSamples`;
- свежесть GPS/health/runtime/snapshots;
- runtime error/warn только агрегатами и с дедупликацией одинаковых событий.

Для runtime logs считать сырые строки как диагностический материал, а не как точное количество инцидентов: один и тот же event может попасть в несколько runtime chunks при retry/overlap. При анализе дедуплицировать по:

```text
event.t + event.level + event.scope + event.message + event.context
```

Для новых app/server сборок лучше дедуплицировать по `deviceId + eventId`. Для старых выгрузок без `eventId` остаётся fallback-правило выше.

## Улучшения формата логов для app/server

Эти изменения нужны не для текущей выгрузки, а для следующих сборок приложения и сервера, чтобы аудит был короче и точнее.

App:

- отправлять в каждый runtime event стабильный `eventId` и `localRecordId`, равные локальному id записи runtime log;
- добавлять структурные поля для ключевых шагов: `operation`, `stage`, `result`, `durationMs`, `adapterId`, `sourcePackageName`, `measuredAtIso`, `receivedAtIso`, `chunkKey`, `snapshotKey`;
- для health-collector событий писать машинно-читаемый результат, а не только текст: `sampleCount`, `hrCount`, `stepsCount`, `spo2Count`, `sourceAdapterId`, `sourcePackageName`, `lookbackHours`, `permissionState`;
- для upload событий явно писать `syncScope`, `chunkKey`, `pendingCount`, `rowCount`, `attempt`, `willRetry`;
- не включать большие request/response bodies в runtime event без лимита; оставлять summary и redacted поля.

Server/export:

- в `runtime_events.json` отдавать `event_id` / `local_record_id`, если приложение прислало их;
- в `manifest.json` добавлять дедуп-сводку runtime: raw events, unique events, raw/unique errors, raw/unique warnings;
- писать компактный `analysis_summary.json`, который собирает counts, freshness, health HR/steps split, GPS freshness, top unique errors/warnings и последние snapshots;
- добавить `--summary-only` для анализа без чтения больших runtime JSON;
- добавить `--redact` перед передачей выгрузок за пределы локальной разработки.
