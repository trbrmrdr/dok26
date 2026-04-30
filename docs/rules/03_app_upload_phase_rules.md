# Правила этапа: сбор и отправка данных приложения

## 1. Главная модель

Приложение должно работать как постоянный сервис сбора и отправки данных. UI только показывает состояние, даёт настройки и запускает permission-flow.

Правила:

- сервис стартует на запуске приложения и продолжает работать, даже если часть разрешений ещё не выдана;
- каждый модуль работает независимо: GPS, Health Connect, BLE/часы, device state, upload;
- если разрешение для модуля появилось, этот модуль включается сразу, без ожидания остальных разрешений;
- все реальные данные сначала пишутся в локальную базу;
- серверная отправка читает только локальную очередь pending;
- при отсутствии сети или сервера данные остаются pending и уходят позже;
- web-версия должна сохранять общую структуру настроек и отправки, но платформенные модули без нужных API просто пропускаются.

## 2. Текущие дефолты настроек

Настройки хранятся на телефоне. Позже они будут переопределяться конфигом с сервера.

Дефолты:

- свежесть runtime/watch/health данных: `60 секунд`;
- GPS interval: `60 секунд`;
- GPS target accuracy: `150 метров`;
- poor accuracy retry: `30 секунд`;
- GPS min distance for save: `50 метров`;
- upload interval: `30 секунд`;
- upload max chunk size: `30 записей`;
- upload enabled: `true`.

Удалённые или неиспользуемые настройки:

- `historySyncMinutes` не управляет текущим сбором и не должен оставаться в UI как runtime-настройка;
- `uploadMaxBatchAgeMinutes` не нужен, потому что ближайший upload tick отправляет даже одну pending-запись;
- `uploadTargetChunkSize` не нужен, потому что мы не ждём целевой размер пачки.

## 3. Upload policy

Chunking нужен для защиты сервера от частых потоковых данных, а не для задержки отправки.

Правила:

- если pending-данные есть, ближайший upload tick пытается отправить их сразу;
- если pending только одна GPS-точка или один health sample, это валидный маленький chunk;
- если pending много, отправляем пачками до `uploadMaxChunkSize`, сейчас максимум `30`;
- разные типы данных отправляются независимо: сбой health не должен блокировать GPS, и наоборот;
- строка помечается uploaded только после успешного ответа сервера по соответствующему chunk;
- пустые health-строки без `hr`, `spo2`, `steps` или `battery` не отправляются на сервер и не должны бесконечно блокировать pending-очередь.

## 4. Регистрация и identity

Регистрация устройства не является частью каждого upload.

Правила:

- `deviceId` сервера должен создаваться и храниться отдельным identity-слоем при старте приложения или сервиса;
- upload использует сохранённый `serverDeviceId`;
- если `serverDeviceId` отсутствует, upload может один раз самовосстановиться через register/bootstrap;
- нельзя выполнять register/bootstrap перед каждой отправкой данных.

## 5. GPS

GPS управляется локальными настройками, затем этими же полями будет управлять серверный конфиг.

Правила:

- нормальный запрос GPS идёт по `gpsIntervalSeconds`;
- если последняя точка хуже `gpsAccuracyTargetM`, следующий запрос идёт по `gpsRetryPoorAccuracySeconds`;
- `gpsMinDistanceM` ограничивает лишнюю запись почти одинаковых точек;
- GPS не ждёт health/watch данных;
- после выдачи location permission GPS должен стартовать сразу, если платформа это поддерживает.

## 6. Health Connect, BLE и часы

Health/часы пишут данные в локальную базу независимо от GPS и upload.

Правила:

- Health Connect, BLE и будущий SDK-слой пишут частичные samples в outbox;
- sample может содержать только `hr`, только `spo2`, только `steps`, только `battery` или комбинацию;
- Health Connect platform cadence/backoff остаётся отдельным ограничением платформы;
- после выдачи Health/Bluetooth/Body Sensors permissions соответствующий модуль должен быть перезапущен сразу;
- если платформа ограничивает background cadence, приложение всё равно должно продолжать upload tick и проверку разрешений.

## 7. Серверный runtime policy

Сервер отдаёт runtime policy, который переопределяет локальные дефолты телефона. Локальные настройки остаются fallback, если сервер недоступен или поле не пришло.

Правила:

- телефон получает policy при register/bootstrap, ручной проверке сервера и периодической серверной связи;
- policy управляет модулями телефона: GPS, Health Connect/system health, BLE/watch, upload и app update;
- если GPS/health/watch данных нет, пустой payload на сервер не отправляется;
- отсутствие данных не мешает телефону получить новый policy;
- upload chunking оптимизирует поток данных, но не задерживает одиночные pending-записи;
- если server policy изменился, приложение показывает локальное уведомление, что активирован новый конфиг;
- если сервер прислал app notice, приложение показывает локальное уведомление без push-инфраструктуры;
- Android update notification остаётся отдельным каналом: сервис может сообщить о новой версии, установка требует Android-confirmation.

Поля policy, которые нужно сохранять совместимыми:

- `latestSyncSeconds`;
- `gpsIntervalSeconds`;
- `gpsAccuracyTargetM`;
- `gpsRetryPoorAccuracySeconds`;
- `gpsMinDistanceM`;
- `uploadIntervalSeconds`;
- `uploadMaxChunkSize`;
- `appUpdateCheckIntervalSeconds`;
- feature flags для GPS, Health Connect, BLE, upload и app update;
- `revision` или `updatedAt`, чтобы клиент понимал смену конфига;
- optional notice: `id`, `title`, `body`.

Серверный policy не должен ломать web: неподдерживаемые платформенные модули просто пропускаются, но общие настройки и upload-слой остаются совместимыми.

## 8. Текущая задача: Health/GPS freshness и удаление demo/sample пути

Контекст задачи от 2026-04-30:

- Health Connect в приложении выглядит так, будто подтягивает старые данные, хотя в источнике уже есть новые.
- Ручной sync из UI может показать данные, а автоматический фон при этом не всегда собирает их в нужный момент.
- GPS и Health должны работать одинаково по принципу outbox: слой собирает реальные данные, storage решает, новая ли запись, upload отправляет только pending.
- Старые/дублирующиеся измерения нельзя сохранять в локальную базу и нельзя отправлять на сервер повторно.
- Все demo/sample данные и видимые demo/sample подписи должны быть убраны из release-пути.

Что уже видно в коде:

- `BackgroundRuntime` для Health Connect местами решает freshness по `device_state_samples`, а не по последнему реальному `vital_samples` / `metric_samples`.
- `HealthConnectBridge` отдаёт последний snapshot из lookback-window; без локальной дедупликации один и тот же старый health sample может попасть в базу повторно с новым local id.
- Steps aggregate должен иметь timestamp последней underlying `StepsRecord`, иначе steps-only результат может получить `now` и выглядеть как новый, хотя источник не обновился.
- GPS policy сейчас сохраняет policy-loop точки без общей storage-проверки на старый timestamp/дубликат; min-distance частично применяется только manual-flow.
- Дефолты в rules и в коде/серверном policy должны быть сведены к одному набору значений.

План исправления:

1. Вынести freshness/dedupe в общий data-core/storage путь:
   - для `vital_samples`, `metric_samples`, `location_samples` перед записью проверять фактическое `measured_at_iso`;
   - если sample не новее последней записи того же слоя/источника или является тем же измерением, не сохранять его;
   - не создавать pending-строку для старого sample.
2. Разделить health timing:
   - Health Connect due считать по последнему health sample (`lastVital` / `lastMetric`), а не по последнему `device_state`;
   - `device_state` оставлять как след попытки/ошибки, но он не должен маскировать отсутствие новых health данных;
   - rate-limit/backoff Health Connect остаётся отдельным стоп-сигналом.
3. Исправить Health Connect timestamp:
   - для steps читать latest `StepsRecord.endTime` даже при preferred source;
   - не присваивать `now` агрегату steps, если underlying steps не обновлялись.
4. Синхронизировать config:
   - проверить `AppSettings.seed`, `AppSettings.fromJson`, `mobile-policy.service.ts` и UI;
   - фактические дефолты GPS/Health/upload должны совпадать с этим rules-файлом;
   - серверный policy должен переопределять только поддержанные поля и не ломать fallback.
5. Доработать listing данных:
   - экран `Данные` должен явно показывать GPS и Health (`vitals` + `metrics`) как реальные локальные списки, а не только маленький recent-срез;
   - server/admin listing должен позволять проверить принятые GPS/Health chunks и timestamps.
6. Убрать demo/sample release-путь:
   - `allowDemoData` удалить из настроек и UI, старые persisted значения игнорировать;
   - кнопки/test device/demo labels не должны существовать в runtime/UI;
   - `ConnectorAdapter.fetchLatest` не должен генерировать pulse/SpO2/battery из текущего ward как fallback;
   - если для слоя/платформы нет реального collector, sync должен завершаться без записи vitals/metrics;
   - видимые подписи `demo / real`, `полное demo`, `sample` в пользовательском UI заменить на реальные нейтральные статусы или убрать.

Definition of done для этой задачи:

- Если Health Connect возвращает тот же старый timestamp, локальная база не получает новую строку.
- Если Health Connect получает новый timestamp, строка появляется в локальной базе и уходит на сервер ближайшим upload tick.
- Если Health Connect permission выдан или обновлён, модуль делает быстрый сбор без ожидания ручного sync.
- GPS не пишет старые/повторные точки и не шлёт их повторно.
- В приложении и серверной админке можно увидеть фактические GPS/Health timestamps и pending/uploaded состояние.
- Release UI не показывает demo/sample надписи.
