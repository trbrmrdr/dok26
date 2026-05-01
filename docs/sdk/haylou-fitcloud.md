# Haylou / FitCloud SDK

Документ фиксирует исследование и правила интеграции Haylou/FitCloud. Активные задачи ведутся в `docs/logs`, а сюда переносится стабильный SDK-контекст.

## Цель

Добавить production-канал для Haylou watches:

- `sourceAdapterId = haylou_fitcloud_sdk`;
- слой приложения: `WatchLayer`;
- уровень: L2 SDK/BLE;
- данные: `hr`, `spo2`, `steps`, `battery` как partial samples;
- запись: только через local storage/outbox, затем upload;
- Health Connect остаётся fallback/diagnostic source.

## Нельзя смешивать каналы

- L1: `android_health_layer` / Health Connect.
- L2 generic: `android_ble_metrics` / стандартный GATT + generic vendor heuristic.
- L2 SDK: `haylou_fitcloud_sdk` / FitCloud SDK.
- L3 research: root/captures/companion DB only.

Запрещено:

- выдавать Haylou SDK samples как Health Connect;
- использовать приватную SQLite-базу Haylou Fun как production collector;
- смешивать Haylou SDK и generic BLE под одним `sourceAdapterId`;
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
- Generic BLE и Health Connect остаются fallback.
- Watch screen показывает watch layers и умеет запускать adapter-specific sync.
- Auto-check watch layers умеет scan/pair/session/sync для saved real devices.

Проверки уже проходили:

- Flutter analyze;
- Flutter test;
- Android `compileDebugKotlin`;
- Android `assembleDebug`;
- Android `assembleRelease`;
- release APK installed on Redmi Note 8T.

## Следующая runtime-проверка

1. Установить/запустить текущую сборку на Redmi Note 8T.
2. Pair/select `HAYLOU RT / LS05s`.
3. Запустить foreground sync.
4. Проверить logs/status для `Haylou FitCloud SDK result`.
5. Если SDK вернул auth/connect failure, проверить bind/login flow или stored user/device binding.

## Research path

Допустимые исследовательские пути:

- `docs/devices/scripts/adb_bt_hci_snoop.sh`;
- APK/smali analysis of `WatchComService`, `FcHealthDataManager`, `HaylouWatchBleUUIDs`;
- SQLite parser только для сравнения факта данных;
- Gadgetbridge/GloryFit как reference по протоколу.

Research не должен попадать в production runtime в обход SDK/storage/outbox.
