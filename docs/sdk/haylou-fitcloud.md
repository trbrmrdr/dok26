# Haylou / FitCloud SDK

Документ фиксирует исследование и правила интеграции Haylou/FitCloud. Активные задачи ведутся в `docs/logs`, а сюда переносится стабильный SDK-контекст.

## Цель

Добавить production-канал для Haylou watches:

- `sourceAdapterId = haylou_fitcloud_sdk`;
- слой приложения: `WatchLayer`;
- уровень: L2 FitCloud SDK;
- данные: `hr`, `spo2`, `steps`, `battery` как partial samples;
- запись: только через local storage/outbox, затем upload;
- Health Connect спрашивается всегда как системный слой; FitCloud SDK спрашивается дополнительно как direct/vendor layer.

## Нельзя смешивать каналы

- L1: `android_health_layer` / Health Connect.
- L2 SDK: `haylou_fitcloud_sdk` / FitCloud SDK.
- L3 research: root/captures/companion DB only.

Запрещено:

- выдавать Haylou SDK samples как Health Connect;
- использовать приватную SQLite-базу Haylou Fun как production collector;
- использовать generic BLE/GATT как production health collector;
- добавлять SDK business logic прямо в экран.

## Зафиксированное устройство

Основной тестовый кейс:

- phone: Redmi Note 8T, Android 10 / API 29, serial `147734e1`;
- watch: `HAYLOU RT`, project/model `LS05s`;
- BLE address: `20:1B:88:F8:99:F4`;
- firmware: `V21.01.004.2.1.1.3.51`;
- companion app: `Haylou Fun`, package `com.yingsheng.hayloufun`, version `V3.7.5`;
- OEM tag: `LIESHENG`.

Device facts живут в `docs/devices/inventory/`.

## Health Connect gap

Haylou Fun содержит Health Connect export implementation, но export закрыт внутренним флагом `is_bind_google_health`.

Текущий вывод:

- Haylou Fun локально хранит реальные HR/steps/sleep/SpO2;
- Health Connect DB в capture содержит `0` rows от `com.yingsheng.hayloufun`;
- Zepp и Mi Fitness в той же Health Connect DB имеют rows;
- значит gap сейчас `Haylou Fun -> Health Connect`, а не `Health Connect -> наше приложение`.

Приложение может диагностировать этот статус, но не должно зависеть от успешного Haylou Fun export.

## FitCloud SDK

Изученный источник:

- GitHub: `htangsmart/FitCloudPro-SDK-Android`;
- SDK version: `3.0.2 / 3.0.2.3`;
- modules: `sdk-base`, `sdk-fitcloud`;
- Maven deps: `com.topstep.wearkit:sdk-base:3.0.2.3`, `com.topstep.wearkit:sdk-fitcloud:3.0.2.3`.

API of interest:

- `FcSDK.Builder`;
- `connector.connect(...)`;
- `connector.dataFeature().syncData()`;
- `connector.settingsFeature().requestLatestHealthData()`;
- `connector.dataFeature().openHealthRealTimeData(...)`;
- `FcSyncDataType.STEP`;
- `FcSyncDataType.TODAY_TOTAL_DATA`;
- `FcSyncDataType.HEART_RATE`;
- `FcSyncDataType.HEART_RATE_MEASURE`;
- `FcSyncDataType.OXYGEN`;
- `FcSyncDataType.OXYGEN_MEASURE`.

## Implementation status

Сделано в app:

- Android Gradle подключает TopStep FitCloud SDK dependencies.
- Native helper: `HaylouFitCloudBridge.kt`.
- MethodChannel method: `collectHaylouFitCloudMetrics`.
- Dart entrypoint: `DeviceScanService.collectHaylouFitCloudMetrics(...)`.
- Connector adapter: `haylou_fitcloud_sdk`.
- `WatchLayer` маршрутизирует Haylou/FitCloud/Liesheng/GloryFit/LS05 identities через SDK collector.
- Samples сохраняются с `sourceAdapterId=haylou_fitcloud_sdk`.
- Health Connect должен запускаться для Haylou/FitCloud всегда, если включён и доступен; FitCloud SDK запускается дополнительно.
- Generic BLE больше не считается рабочим fallback для health data.
- Watch screen показывает watch layers и умеет запускать adapter-specific sync.
- Auto-check watch layers умеет scan/pair/session/sync для saved real devices.
- Haylou Health Connect fallback фильтруется по source: данные `Mi Fitness / com.xiaomi.wearable` не сохраняются под Haylou device.
- Foreground sync-state должен различать FitCloud SDK result, Health Connect result и empty/failure.

Проверки уже проходили:

- Flutter analyze;
- Flutter test;
- Android `compileDebugKotlin`;
- Android `assembleDebug`;
- Android `assembleRelease`;
- release APK installed on Redmi Note 8T.

## Текущий live-статус

Последняя проверка на `Redmi Note 8T / 147734e1` с `HAYLOU RT / LS05s`:

- Watch Guard может создать Haylou binding и вызвать `collectHaylouFitCloudMetrics`;
- `connector.connect(... bindOrLogin=false ...)` не доходит до usable SDK data и даёт timeout через 25 секунд;
- SDK samples: `0`;
- generic BLE после SDK-timeout может открыть GATT и discover services, но даёт только battery-only/неполезный payload; это не production route;
- Health Connect fallback возвращал `Mi Fitness / com.xiaomi.wearable`, но теперь отклоняется как не-Haylou source;
- Haylou Fun service быстро автозапускается после `force-stop`, поэтому чистое освобождение transport требует отдельного device-lab режима.

## Следующая runtime-проверка

1. Добавить диагностический SDK probe, а не расширять production persistence.
2. В probe логировать:
   - `connect` с `bindOrLogin=false`;
   - `connect` с `bindOrLogin=true`;
   - connector state timeline;
   - battery request;
   - latest health request;
   - history `syncData`;
   - итоговый stage timeout/error.
3. Проверить probe при закрытом/остановленном Haylou Fun и при открытом Haylou Fun.
4. Если `bindOrLogin=true` требует подтверждение на часах или ломает companion binding, оставить это как manual diagnostic mode, не background runtime.
5. Только после успешного SDK data расширять persisted metrics.

## Research path

Допустимые исследовательские пути:

- `docs/devices/scripts/adb_bt_hci_snoop.sh`;
- APK/smali analysis of `WatchComService`, `FcHealthDataManager`, `HaylouWatchBleUUIDs`;
- SQLite parser только для сравнения факта данных;
- Gadgetbridge/GloryFit как reference по протоколу.

Research не должен попадать в production runtime в обход SDK/storage/outbox.
