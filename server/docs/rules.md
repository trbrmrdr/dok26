# Server rules

Сервер должен оставаться компактным и source-agnostic. Mobile app, Health Connect, BLE, Haylou/FitCloud, Zepp и будущие vendor SDK сходятся в нормализованные chunk-контракты.

## Общие правила

- Route module валидирует HTTP и вызывает service.
- SQL живёт в service/helper, а не разрастается внутри route.
- Core filters и relations должны быть явными колонками.
- JSONB допустим для контролируемых расширений: `meta`, `raw`, `summary`, `events`, `samples`, `points`.
- Ingest endpoints должны быть идемпотентными.
- Исходные временные метки устройства/провайдера сохраняются; серверное время не заменяет `measured_at`, кроме случая, когда источник вообще не дал timestamp.
- Для отладки ingest нужно разделять время измерения, локального получения на телефоне, начала upload на клиенте, приема сервером и выдачи admin list. Эти поля не должны подменять друг друга.
- Сервер не должен диктовать мобильному приложению внутреннюю UI/runtime архитектуру.

## База данных

`server/schema.watch_guard_mvp.sql` является полной актуальной схемой для создания базы с нуля. Любая кастомизация или изменение серверной БД должно быть внесено в этот файл полностью, а не только в отдельный патч.

Для уже существующей базы обязательно создаётся отдельный SQL-скрипт рядом в `server/`, который пользователь может выполнить вручную. Скрипт должен быть идемпотентным: использовать `IF NOT EXISTS` и безопасные проверки там, где это поддерживается.

Патч для существующей базы должен содержать только необходимые DDL/DML изменения. Backfill, массовые `UPDATE`, `DELETE`, `DROP`, изменение ограничений и другие операции с риском потери или искажения данных добавляются только после явного решения в задаче и должны быть отдельно описаны в task log.

## Identity

`devices.id` создаёт сервер.

`stable_device_key` обозначает стабильную identity устройства/установки в нашей системе. Диагностические поля не должны сами создавать новое устройство при обычном обновлении приложения:

- `app_version`;
- `package_name`;
- `vendor`;
- `model`;
- `os_version`;
- `platform`;
- `device_kind`;
- `capabilities`;
- `permission_state`;
- `meta`.

Версия приложения для исторической диагностики хранится на source chunk/snapshot уровне, а не выводится из текущей строки `devices`. Новые ingest payloads должны сохранять `sourceAppVersion` и `sourcePackageName` в `location_chunks`, `health_chunks`, `device_snapshots` и `runtime_log_chunks`. Старые rows не backfill-ятся и читаются через fallback к текущей версии устройства.

Per-device key хранится в `device_keys` как prefix + hash, а не как открытый секрет.

## Ingest

Mobile ingest принимает chunks:

- location chunks;
- health chunks;
- runtime log chunks;
- device snapshots.

Повторный upload того же `chunk_key` не должен создавать дубль.

Runtime log events нормализуются без потери диагностических полей. Сервер должен сохранять поля, пришедшие на верхнем уровне event или внутри `context`:

- `eventId`;
- `tags`;
- `operation`;
- `stage`;
- `result`;
- `durationMs`;
- `adapterId`;
- `sourcePackageName`;
- `sentAtIso`;
- `measuredAtIso`;
- `receivedAtIso`;
- `localRecordId`;
- `chunkKey`;
- `snapshotKey`;
- `error`;
- `stackTrace`.

`runtime_log_chunks.summary` должен оставаться компактным read-helper: first/last message, warn/error counts, scopes, tags, operations и границы времени events.

## Admin

Админка является рабочим инструментом разработки и диагностики. Она должна показывать не только generic CRUD, но и device detail, linked device scopes, charts, map и runtime diagnostics.

Device detail читает GPS, health, runtime events и snapshots через diagnostic window как единую временную историю. Старые отдельные device-detail блоки для тех же потоков не должны возвращаться как основной UX.

Generic storage/read-model таблицы в sidebar допустимы как ручной диагностический доступ, но основной рабочий путь по конкретному телефону остаётся `Devices` -> device detail -> diagnostic window.
