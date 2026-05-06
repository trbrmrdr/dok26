# App runtime and upload

Документ фиксирует стабильную модель постоянного сбора данных, локального outbox и отправки на сервер.

## Главная модель

Приложение работает как сервис сбора и отправки данных. UI не владеет сбором, а показывает состояние, настройки и permission-flow.

Модули работают независимо:

- GPS;
- Health Connect / system health;
- BLE/watch/vendor SDK;
- device state;
- runtime logs;
- upload.

Если разрешение для модуля появилось, модуль включается без ожидания остальных разрешений.

Runtime-последовательность задаёт policy dispatcher:

- каждый модуль формирует request: supported/enabled/due/blocked + reason/context;
- policy сортирует разрешённые steps в одном месте;
- server policy sync выполняется первым, чтобы остальные steps использовали свежий конфиг;
- ошибка одного step не останавливает следующие steps;
- upload остаётся отдельным step и не зависит от успеха GPS, Health Connect, BLE или SDK.

## Local-first flow

Правила:

- реальные данные сначала пишутся в локальную базу или локальный outbox;
- серверная отправка читает только pending rows;
- при отсутствии сети данные остаются pending;
- строка помечается uploaded только после успешного ответа сервера;
- разные типы данных отправляются независимо: сбой health не блокирует GPS.
- один автоматический upload-run дренирует pending-очередь несколькими server chunks подряд, пока очередь не опустеет или сеть/сервер не вернут ошибку.

## Transfer timestamps

Upload payloads разделяют несколько временных отметок:

- `measuredAtIso` / `recordedAtIso` - исходное время измерения или события;
- `receivedAtIso` в GPS/health/device-state local records - когда приложение получило запись от OS/health/watch layer;
- `clientSentAtIso` на уровне GPS/health/runtime chunk и snapshot - когда клиент начал HTTP upload;
- server `received_at` выставляется сервером и не присылается клиентом.

Эти поля нужны для диагностики задержек и не должны использоваться как замена времени измерения.

## Runtime logs outbox

Runtime logs являются длинным локальным потоком и хранятся в SQLite-таблице `runtime_log_samples`.

Правила:

- `runtimeLog(...)`, прямые `AppDebugConsole.log(...)` и `AppDebugConsole.network(...)` пишут события в устойчивый outbox;
- текущая Logarte/debug-консоль остаётся визуальным отображением и не заменяет локальное хранилище;
- pending upload читает runtime logs oldest-first, максимум по 30 events;
- лимит 30 относится к одному server chunk, а не ко всему автоматическому run;
- при восстановлении сети накопленные runtime logs выгружаются до пустой очереди; клиент не оставляет часть данных на следующий интервал, если сервер продолжает принимать chunks;
- после успешного upload строки не удаляются, а помечаются `upload_state=uploaded` и получают `uploaded_at_iso`;
- retry использует стабильный `chunkKey = runtime:<firstEventId>:<lastEventId>:<count>`;
- `tags` и `context` отправляются вместе с событием, а чувствительные ключи/headers редактируются до записи и отправки;
- module events пишутся в едином формате `module`, `step`, `status`, `reason`, `context`;
- повторяющиеся info-level tick/skipped/no-pending события троттлятся локально, warn/error/fatal не троттлятся;
- успешный flush, в котором были только runtime logs, не создаёт новые info-level self-logs о загрузке логов.

## Diagnostic logs window

Top-right app/version badge открывает app-owned окно `Логи`. Это основной локальный diagnostic UX; stock Logarte dashboard не должен быть видимым основным экраном для пользователя.

Окно `Логи` объединяет локальные диагностические потоки:

- persisted runtime logs;
- device-state records;
- GPS/location records;
- Health vital records;
- Health metric records.

Правила:

- вверху показываются upload status, last upload, next upload и действие `Выгрузить`;
- список фильтруется по upload status, source/type, level, scope, tags и search;
- logical types/tags должны явно показывать слои: GPS, Health, Layer, Permission, Upload, Server, Network, Watch, Update, Runtime, Device;
- row expansion показывает context, tags, error, stackTrace или детали device/local record;
- `clear` из этого окна очищает только persisted runtime logs;
- GPS/Health/device-state/database rows нельзя удалять через logs window без отдельного явно принятого destructive flow;
- после manual upload или automatic upload diagnostics list должен обновляться, чтобы были видны новые `upload_state` и `uploaded_at_iso`.

## Upload defaults

Текущие дефолты MVP:

- runtime/watch/health freshness: `60 секунд`;
- GPS interval: `60 секунд`;
- GPS target accuracy: `150 метров`;
- poor accuracy retry: `30 секунд`;
- GPS min distance: `50 метров`;
- upload interval: `30 секунд`;
- upload max chunk size: `30`;
- upload enabled: `true`.

Удалённые настройки не должны возвращаться в release UI:

- `historySyncMinutes`;
- `uploadMaxBatchAgeMinutes`;
- `uploadTargetChunkSize`;
- `allowDemoData`.

## Identity и registration

Регистрация устройства не выполняется перед каждым upload.

Правила:

- приложение хранит `appInstallId`;
- сервер создаёт и возвращает `serverDeviceId`;
- upload использует сохранённый `serverDeviceId`;
- stale registration может очистить `serverDeviceId`, но не должна терять стабильную локальную identity;
- `appVersion`, `packageName`, build и permission state являются диагностикой, а не identity.

## Source app version

`appVersion` и `packageName` устройства остаются latest/current состоянием карточки `devices`, но диагностическая история должна знать, какой билд записал конкретные данные.

Правила:

- local outbox records получают `sourceAppVersion` и `sourceAppPackageName` в момент локальной записи, не в момент upload;
- pending rows, созданные до обновления приложения, должны уйти с прежней source app version даже если upload случился после update;
- upload chunk не смешивает разные source app version/package: если в очереди есть old/new rows, они уходят отдельными chunks;
- chunk payload для GPS, health, runtime logs и snapshots отправляет `sourceAppVersion` и `sourcePackageName` на уровне chunk/snapshot;
- health sample `sourcePackageName` остаётся package источника данных Health Connect/vendor, а `sourceAppPackageName` относится к нашему приложению.

## Mobile API

Flutter-клиент использует `/api/mobile/*`:

- `POST /api/mobile/devices/register`
- `GET /api/mobile/devices/:deviceId/bootstrap`
- `GET /api/mobile/devices/:deviceId/policy`
- `PATCH /api/mobile/devices/:deviceId/state`
- `POST /api/mobile/location/chunks`
- `POST /api/mobile/health/chunks`
- `POST /api/mobile/runtime/log-chunks`
- `POST /api/mobile/snapshots`
- `GET /api/mobile/sync/cursors/:deviceId`
- `POST /api/mobile/sync/ack`

Production URL берётся из `AppEnvironment.productionServerBaseUrl`, либо из build-time `WATCH_GUARD_SERVER_URL`. Старые persisted profile overrides не управляют каналом отправки.

Для локальной отладки с физического телефона нельзя использовать `localhost`, потому что он указывает на сам телефон. Если сервер запущен на компьютере, приложение на телефоне должно использовать LAN URL компьютера, например `http://192.168.1.10:4100/`. Server startup logs печатает `Local server URL`, `Phone debug URL` и все найденные LAN URLs.

## Chunk keys

`chunkKey` должен быть стабильным для retry одной и той же пачки:

- location: `loc:<firstLocalId>:<lastLocalId>:<count>`;
- health: `health:<firstLocalId>:<lastLocalId>:<count>`;
- runtime logs: `runtime:<firstEventId>:<lastEventId>:<count>`.

Нельзя использовать `now` в `chunkKey`, иначе retry создаст новый серверный chunk.

## GPS

GPS работает по локальной policy или server policy fallback:

- обычный запрос идёт по `gpsIntervalSeconds`;
- плохая точность повторяется по `gpsRetryPoorAccuracySeconds`;
- background runtime сохраняет реальные новые точки телефона по времени измерения, даже если координаты совпали с прошлой точкой;
- `gpsMinDistanceM` остаётся настройкой для foreground/manual flow и будущей оптимизации, но не должен мешать доставке реальных background-точек;
- GPS не ждёт health/watch данных;
- старые точки с тем же или более ранним `measuredAtIso` не должны создавать новые pending rows.

## Health, BLE и SDK

Health Connect, BLE и SDK-слои пишут partial samples:

- `hr`;
- `spo2`;
- `steps`;
- `battery`;
- комбинации этих полей.

Пустые health rows не отправляются на сервер и не должны блокировать pending-очередь.

Для freshness/dedupe важен исходный `measuredAtIso`, а не момент чтения. Если источник возвращает старое измерение, новая pending row не создаётся.

## Server policy

Серверный runtime policy переопределяет локальные дефолты, но локальные настройки остаются fallback.

Policy может управлять:

- GPS;
- Health Connect/system health;
- BLE/watch/vendor SDK;
- upload;
- app update;
- notice/local notification.

Unsupported modules на web или другой платформе пропускаются без ошибки.

## App auto-update

Автообновление приложения является частью app runtime, но не меняет серверную модель хранения APK.

Правила:

- после установки текущего server build состояние update должно сбрасываться в `up_to_date`;
- если установленный `versionCode` равен server metadata или выше, UI не должен снова показывать кнопку установки той же версии;
- cooldown не может возвращать старый active update state без проверки текущей установленной версии;
- ручная установка перед действием должна обновлять metadata и не держаться за старый `latestDownloadUrl`;
- перед повторным открытием установщика клиент проверяет локальный APK-файл через platform bridge;
- если APK URL недоступен, клиент проверяет свежую metadata и переключается на новый fingerprint либо показывает понятную ошибку;
- download progress должен обновляться в UI во время операции, а не только после завершения;
- progress/error notification не должна исчезать молча при ошибке скачивания;
- auto prompt key привязан к APK fingerprint/version/fileName, а не к промежуточному `status`, чтобы возврат из системного installer не создавал prompt-loop;
- UI-действия разделяются по смыслу: `Проверить`, `Скачать`, `Обновить`, `Разрешить установку`, `Не сейчас`.

## Demo/sample path

Release path не должен генерировать фейковые pulse/SpO2/battery. Если реального collector нет, sync завершается без записи vitals/metrics. Видимые demo/sample подписи не должны оставаться в пользовательском runtime UI.
