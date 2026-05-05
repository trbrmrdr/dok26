# Xiaomi / Mi Fitness: изучение health-layer

## Цель

Понять, отдаёт ли подключенный Android-телефон данные пульса от Xiaomi/Redmi часов, как в приложении устроен Health Layer, и нужен ли отдельный Xiaomi SDK путь.

## Устройство

- телефон: `Redmi Note 8T`
- серийный номер: `147734e1`
- Android: `10`, SDK `29`
- приложение часов: `Mi Fitness`, пакет `com.xiaomi.wearable`, версия `3.53.1i`
- часы в базе Mi Fitness: `Redmi Watch 5 Active`
- BLE-адрес часов, увиденный исследовательскими командами: `04:DA:28:B8:10:D7`
- Mi Fitness device id: `891274013`

Сырые выгрузки лежат в `docs/devices/captures/xiaomi_health_147734e1_20260502/` и не должны попадать в git.

## Что уже найдено

- На телефоне установлен Health Connect provider: `com.google.android.apps.healthdata`, версия `2026.02.19.01.release`.
- Экран настроек Health Connect на Android 10 открывается через `androidx.health.ACTION_HEALTH_CONNECT_SETTINGS`.
- `MANAGE_HEALTH_PERMISSIONS` на этом Android 10 не открывается; приложению нужен provider settings / request-permissions flow.
- У Watch Guard есть read-доступы Health Connect для нужного L1-набора. Runtime prefs показывали:
  - `health_connect_available=true`
  - `health_connect_permissions_granted=true`
  - `health_connect_last_source_package_name=com.xiaomi.wearable`
  - `health_connect_last_source_label=Mi Fitness`
- В базе Health Connect есть строки от Mi Fitness:
  - HR-like series rows: `data_type_id=56`, последнее окно `2026-05-02 16:30:00..16:59:59 UTC`, последнее обновление `2026-05-02 16:54:12 UTC`, client id содержит `hr`.
  - SpO2-like sample rows: `data_type_id=43`, последнее значение `2026-04-23 21:08:30 UTC`, client id содержит `spo2`.
  - steps rows: `data_type_id=13`, последнее обновление `2026-04-30 02:05:41 UTC`, client id содержит `step`.
- В локальной базе Watch Guard есть реальная сохранённая vital-запись:
  - `measured_at_iso=2026-05-02T16:55:00Z`
  - `pulse=68`
  - `source_package_name=com.xiaomi.wearable`
  - `source_label=Mi Fitness`
  - `source_adapter_id=android_health_background`
  - `upload_state=uploaded`
- Runtime logs подтверждают чтение Health Connect и upload на сервер:
  - `Health Connect background sync finished with status=ok ... pulse 68 bpm ... Источник: Mi Fitness`
  - `POST /api/mobile/health/chunks 201`
- Локальная `device_db` Mi Fitness содержит привязанное устройство `Redmi Watch 5 Active`; чувствительные ключи/токены были найдены, но намеренно не копируются в документы.
- Bluetooth state подтверждает, что часы есть как bonded/connected системное Bluetooth-устройство. Mi Fitness запущен foreground и в процессе `:device`, но текущая карта GATT client в момент снимка не показала, что `com.xiaomi.wearable` держит GATT client connection.

## Как сейчас устроен health layer в приложении

- `WatchLayer.refreshSelectedWard` выбирает маршрут:
  - нет активного BLE device + доступен Health Connect -> `_refreshSelectedWardFromAndroidHealthOnly`;
  - Android `vendor_sdk` / `health_layer` device -> L1 Health Connect плюс L2 generic BLE collectors;
  - Haylou identity -> сначала Haylou/FitCloud SDK, затем generic BLE fallback, затем Health Connect fallback;
  - Zepp identity -> Zepp placeholder/internal SDK route.
- Android native bridge:
  - `HealthConnectBridge.collectMetrics` читает `HeartRateRecord`, `OxygenSaturationRecord`, `StepsRecord`.
  - Сначала пробует cached source package, потом fallback на все origins.
  - При необходимости расширяет окно чтения до 24h.
- Persistence:
  - vitals сохраняются в SQLite `vital_samples`;
  - дополнительные метрики вроде steps сохраняются в `metric_samples`;
  - upload отправляет normalized health chunks в `/api/mobile/health/chunks`.

## Вывод по Xiaomi SDK

- В приложении есть отдельный placeholder source adapter `xiaomi_wearable_sdk`, но рабочего Xiaomi watch/app SDK bridge пока нет.
- На этом телефоне рабочий production-путь сейчас такой:

```text
Redmi Watch 5 Active -> Mi Fitness -> Android Health Connect -> Watch Guard Health Layer -> local outbox -> server health chunk
```

- `com.xiaomi.wearable` показывает внутренние health-provider компоненты, но provider permission имеет protection `signature/privileged`; это нельзя считать обычным SDK route для стороннего APK.
- Публичные документы Xiaomi Health Cloud SDK описывают partner/cloud API с Xiaomi OAuth и чтением/записью datasets. Это не локальный bridge к часам и не цель этой задачи.

## Продолжение SDK-исследования

Проверено после первого подтверждения Health Connect:

- Manifest Mi Fitness объявляет `com.xiaomi.wearable.permission.health_provider` с protection `preinstalled|privileged|signature`.
- Mi Fitness объявляет normal `DEFAULT_READ_DATA` / `DEFAULT_WRITE_DATA`, но прямые запросы к `content://com.xiaomi.wearable.provider.main` и `content://com.xiaomi.wearable.provider.device` не вернули публичных строк.
- `content://com.xiaomi.wearable.provider.search` отдаёт только searchable entry points внутрь Mi Fitness.
- Mi Fitness содержит внутренние device manager activities/services и сам владеет Xiaomi watch pairing/transport.
- Mi Fitness запрашивает Health Connect write permissions для HR, SpO2, steps, calories, exercise, sleep и связанных метрик.
- Официальные документы Xiaomi Health Cloud SDK описывают partner/OAuth/cloud `DataSource` и `DataSet` API, включая `TYPE_HEART_RATE_BPM`. Это записано только как отвергнутый исследовательский контекст.

Практический вывод:

- Используем Health Connect как подтверждённый Android system layer.
- Не строим Xiaomi cloud/profile route в этой задаче. Цель SDK-направления - локальный/официальный watch-app bridge, который в коде называется `xiaomi_wearable_sdk`.
- Root-исследование Mi Fitness DB оставляем только диагностикой, потому что production APK не может опираться на root или private app data.
- Xiaomi UI уводим от BLE add/search как основного пути. Вместо этого показываем доступность источников и статус данных.

## 2026-05-02: решение по UI

Правки от пользователя:

- Root нужен только для исследования.
- BLE не используется и не должен быть видимым user-facing diagnostic/source block.
- Haylou и Zepp продолжаются в отдельных задачах; их SDK routes нельзя ломать при изменении Xiaomi UI.
- Watch UI должен показывать Health Connect плюс три SDK-семейства: Xiaomi Wearable SDK, Haylou/FitCloud SDK и Zepp App SDK.
- В storage/UI должны быть только реальные данные. Поле `samples` в `HealthConnectBridge.kt` означает реальные прочитанные records, а не примеры; synthetic sample rows создавать нельзя.

Что было сделано:

- Добавлен `xiaomi_wearable_sdk` как отдельный placeholder source adapter.
- Watch screen переведён из scan/pair/BLE flow в source cards:
  - Health Connect
  - Xiaomi SDK
  - Haylou FitCloud SDK
  - Zepp App SDK
- С Watch screen убраны user-facing add/scan, Bluetooth, pair и BLE session actions.
- Сохранены saved integrations и active SDK sync path, чтобы не удалить существующую работу Haylou/Zepp.
- Watch diagnostics обновлены так, чтобы system-only Health Connect считался валидным active source даже без активного SDK device.

## 2026-05-02: правка по cloud

Правка от пользователя:

- Не работаем с cloud storage, Xiaomi profiles, Xiaomi OAuth или cloud datasets.
- Цель - только watch/app SDK communication плюс Health Connect fallback.
- Root остаётся research-only на Redmi.
- Haylou/FitCloud и Zepp SDK routes должны оставаться видимыми и не должны ломаться.

Решение:

- Переименовать Xiaomi SDK placeholder из `xiaomi_health_cloud_sdk` в `xiaomi_wearable_sdk`.
- Считать ранние заметки Xiaomi Health Cloud только отвергнутым исследованием: они объясняют, что именно мы не строим.
- UI copy должен говорить Xiaomi Wearable SDK / watch-app SDK bridge, а не SDK/cloud.
- Production data должна приходить только из реальных источников: сейчас Health Connect records, позже Xiaomi Wearable SDK records только после появления настоящего bridge.

Что сделано после правки:

- App adapter enum/class/id переименованы в `xiaomi_wearable_sdk` / `XiaomiWearableSdkAdapter`.
- Watch screen source cards и diagnostics copy теперь описывают Xiaomi watch/app SDK, а не cloud.
- Haylou/FitCloud и Zepp adapter ids оставлены без изменений.
- Xiaomi device lab notes обновлены: внешний Xiaomi account/API route не является целью.
- Stable app status обновлён: Xiaomi Wearable SDK указан отдельно от Health Connect и generic BLE.
- Tests обновлены так, чтобы source matching отдельно различал `xiaomi_wearable_sdk`, Health Connect, Haylou/FitCloud и Zepp.

Проверка после правки:

- `/Users/trbrmrdr/Library/Flutter/bin/dart format ...` - прошёл, 7 файлов проверены, 0 изменены.
- `/Users/trbrmrdr/Library/Flutter/bin/flutter analyze` - прошёл без замечаний.
- `/Users/trbrmrdr/Library/Flutter/bin/flutter test` - прошёл, 25 тестов.

## Изменения кода в этой задаче

- `app/lib/features/screens/watch_screen.dart`: tile `Последний Health Connect пакет` теперь показывает pulse, SpO2 и battery из последней vital-записи, а не только source/steps.
- `app/lib/core/services/device_lab_service.dart`: добавлен Android-профиль `Redmi Watch 5 Active` с route Mi Fitness -> Health Connect и troubleshooting steps.
- `app/lib/core/sync/connector_adapter.dart`: добавлен `xiaomi_wearable_sdk` как отдельный SDK source adapter.
- `app/lib/core/models/watch_diagnostics.dart`: source matching и Health Connect-only diagnostics теперь различают реальные source adapters и не зависят от BLE/device selection.

## Что делать на телефоне

1. Pair/connect Xiaomi watch внутри Mi Fitness, не внутри Watch Guard.
2. В Mi Fitness держать часы рядом и запускать foreground refresh/sync.
3. Если нужен свежий pulse, запустить ручное измерение heart-rate на часах.
4. Открыть Health Connect и проверить:
   - у Mi Fitness есть write access к heart rate / SpO2 / steps;
   - у Watch Guard есть read access к heart rate / SpO2 / steps.
5. В Watch Guard нажать `Health sync` / `Sync Health Connect now`.
6. Проверить `Последний Health Connect пакет`: source должен быть `Mi Fitness`, pulse должен быть отдельной строкой.

## Acceptance

- Подтверждено, что Mi Fitness записал HR data в Health Connect.
- Подтверждено, что Watch Guard прочитал эти данные и сохранил/uploaded pulse `68`.
- Текущий blocker не в Health Connect read; хрупкая часть - то, когда Mi Fitness создаёт свежие rows после watch sync.

## 2026-05-03: восстановление контекста и новый план

Пользователь уточнил, что нужно продолжить глубокое изучение Redmi/Xiaomi и искать SDK без cloud/profile/OAuth. Контекст восстановлен из:

- `docs/sdk/xiaomi-mi-fitness.md`
- `docs/logs/2026-05-02-xiaomi-health-layer.md`
- `app/docs/status.md`
- `docs/devices/inventory/redmi_note_8t_147734e1.md`

Что видно сейчас:

- Redmi Note 8T подключён по ADB как `147734e1`; второй телефон тоже подключён, поэтому все ADB-команды по Redmi должны идти строго с `-s 147734e1`.
- Текущий production baseline уже работает: `Redmi Watch 5 Active -> Mi Fitness -> Health Connect -> Watch Guard -> server`.
- Root на Redmi есть через `su`, но root остаётся только research-only.
- Логи и SDK-документы уже переведены на русский.
- В git есть незакоммиченные правки приложения и документации; их нельзя перетирать.

Что найдено по официальному Xiaomi SDK направлению:

- Xiaomi Vela JS App docs описывают wearable Quick App framework.
- `@system.interconnect` даёт связь watch app с paired mobile app без cloud: connection state, diagnosis, send, onmessage/onopen/onclose/onerror.
- Официальный Xiaomi Wear third-party API PDF описывает Android API поверх `Wearable.*Api`:
  - connected nodes;
  - permission check/request;
  - device status query/subscribe: connection, battery, charging, wearing, sleep;
  - app-to-watch messages;
  - notifications;
  - service connection listener.
- Это подходит под направление `xiaomi_wearable_sdk`, но пока не доказывает доступ к HR/SpO2/steps history.
- Для health values основной подтверждённый путь пока остаётся Health Connect.
- Отдельный риск: публичные Xiaomi FAQ для REDMI Watch 5 говорят, что third-party app download не поддерживается. Для `Redmi Watch 5 Active` нужно проверить живой Mi Fitness debug / Third-Party Apps / RPK install path.

Рабочий план дальше:

1. Зафиксировать официальный Xiaomi SDK research в стабильном `docs/sdk/xiaomi-mi-fitness.md`.
2. Проверить на Redmi, есть ли в текущем Mi Fitness debug/third-party-app/RPK install flow для конкретных часов.
3. Найти Android SDK artifact/demo для `Wearable.getNodeApi`, `Wearable.getMessageApi`, `Wearable.getAuthApi`.
4. Если artifact доступен, собрать минимальный native Android probe behind feature flag:
   - service connection status;
   - get connected nodes;
   - query connection/battery/wearing/sleep;
   - request/check permissions;
   - message channel availability.
5. Если artifact недоступен публично, сделать controlled reverse engineering Mi Fitness только для имён SDK packages/classes/services:
   - APK/source paths;
   - manifest services/providers/permissions;
   - dex class names around `Wearable`, `NodeApi`, `MessageApi`, `AuthApi`;
   - без токенов, account data и private DB в production.
6. Параллельно улучшить текущий рабочий Xiaomi baseline:
   - diagnostics в UI: Mi Fitness version, watch model, Health Connect write/read state, last Mi Fitness values;
   - явные timestamps: measurement time, Mi Fitness/Health Connect update time, Watch Guard read/upload time;
   - понятное состояние `Xiaomi Wearable SDK unavailable -> active fallback Health Connect`.
7. После каждого шага дописывать этот лог и переносить стабильные выводы в `docs/sdk/xiaomi-mi-fitness.md`.

Definition of done для следующего этапа:

- Мы точно знаем, доступен ли официальный Xiaomi Wear/Vela SDK для обычной Android-сборки Watch Guard.
- Мы точно знаем, поддерживает ли конкретный Redmi Watch 5 Active установку/запуск стороннего watch app.
- Если SDK доступен, в приложении есть минимальный `XiaomiWearableBridge` probe без cloud/profile/root dependency.
- Если SDK недоступен или часы не поддерживают сторонний app, это явно показано в UI и документации, а рабочий Xiaomi путь остаётся Health Connect.
