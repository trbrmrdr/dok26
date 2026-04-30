# Правила задачи: Haylou / FitCloud SDK integration

Контекст задачи от 2026-04-30: интегрируем популярные часы Haylou, в первую очередь `HAYLOU RT / LS05s`, так чтобы данные попадали в наш Watch/Health слой и дальше в локальный outbox/upload.

## 1. Главная цель

Нужно добавить реальный production-канал для Haylou как отдельный источник часов:

- `sourceAdapterId = haylou_fitcloud_sdk`;
- слой: `WatchLayer`;
- уровень: L2 SDK/BLE;
- данные: `hr`, `spo2`, `steps`, `battery` как partial samples;
- запись: только через общий local storage/outbox, без прямой отправки в сервер в обход data-core.

## 2. Нельзя смешивать каналы

Каналы остаются независимыми:

- L1: `android_health_layer` / Health Connect.
- L2 generic: `android_ble_metrics` / стандартный GATT + generic vendor heuristic.
- L2 Haylou SDK: `haylou_fitcloud_sdk` / FitCloud SDK.
- L3 research: root/captures/companion DB only.

Запрещено:

- выдавать данные Haylou SDK как Health Connect;
- выдавать приватную SQLite-базу Haylou Fun как production collector;
- смешивать Haylou SDK samples с generic BLE samples под одним `sourceAdapterId`;
- добавлять business-логику Haylou в экран напрямую.

## 3. Зафиксированные факты по устройству

Текущие факты берём из:

- `devices/inventory/haylou_watch_notes.md`;
- `devices/captures/2026-04-30_haylou_health_check_147734e1/*`;
- `devices/captures/2026-04-30_healthconnect_db_147734e1/healthconnect_summary.txt`;
- `captures/haylou_apk_147734e1_20260430_070943/apktool_decoded/*`.

Подтверждено:

- часы: `HAYLOU RT`, модель/project `LS05s`;
- BLE address: `20:1B:88:F8:99:F4`;
- companion: `Haylou Fun`, package `com.yingsheng.hayloufun`, version `V3.7.5`;
- Haylou Fun хранит реальные HR/steps/sleep/SpO2 в своей базе;
- Health Connect содержит `0` строк от `com.yingsheng.hayloufun`;
- APK Haylou Fun содержит `sdk-fitcloud_release`, `com.topstep.fitcloud.sdk.*`, `WatchComService`, `FcHealthDataManager`.

## 4. Health Connect остаётся fallback, не основной Haylou-путь

Haylou Fun умеет экспортировать в Health Connect, но export закрыт внутренним флагом `is_bind_google_health`.

Правила:

- Health Connect path для Haylou считается L1 fallback;
- приложение может диагностировать, что Haylou Fun зарегистрирован, но не пишет строки;
- приложение не может принудительно включить export Haylou Fun;
- production-интеграция Haylou не должна зависеть от успешного Haylou Fun -> Health Connect export.

## 5. Основной SDK-путь

Основной путь для Haylou:

`Watch Guard Android bridge -> FitCloud SDK -> Haylou watch -> normalized DeviceMetricsResult -> WatchLayer -> StorageLayer -> upload`

FitCloud SDK источник:

- GitHub: `htangsmart/FitCloudPro-SDK-Android`;
- SDK version seen: `3.0.2 / 3.0.2.3`;
- required modules: `sdk-base`, `sdk-fitcloud`;
- SDK APIs of interest:
  - `FcSDK.Builder`;
  - `FcConnector.connect(...)`;
  - `FcDataFeature.syncData()`;
  - `FcSettingsFeature.requestLatestHealthData()`;
  - `FcDataFeature.openHealthRealTimeData(...)`;
  - `FcSyncDataType.STEP`, `HEART_RATE`, `HEART_RATE_MEASURE`, `OXYGEN`, `OXYGEN_MEASURE`, `TODAY_TOTAL_DATA`.

## 6. Интеграционный порядок

Порядок работ:

1. Добавить Android dependency/repository для FitCloud SDK без ломки текущего Flutter/Android build.
2. Создать отдельный native helper/bridge для Haylou FitCloud SDK, не раздувая `MainActivity`.
3. Добавить MethodChannel method вроде `collectHaylouFitCloudMetrics`.
4. В Dart добавить отдельный метод `DeviceScanService.collectHaylouFitCloudMetrics(...)`.
5. В `WatchLayer` запускать Haylou SDK collector только для устройств, похожих на Haylou/FitCloud/Liesheng/GloryFit или для adapter id `haylou_fitcloud_sdk`.
6. Persist делать отдельным source:
   - `sourceAdapterId = haylou_fitcloud_sdk`;
   - `sourceLabel = Haylou FitCloud SDK`;
   - `sampleMode = sdk_sync` или `latest_health`.
7. Generic BLE collector оставить fallback, а не удалять.

## 7. Минимальный MVP

MVP считается успешным, если:

- Android build собирается с FitCloud SDK dependency;
- bridge может вернуть понятный `DeviceMetricsResult`, даже если устройство не подключилось;
- для успешного SDK sync появляются samples с фактическим timestamp;
- samples пишутся в локальную базу через существующий WatchLayer/storage путь;
- Health Connect и generic BLE продолжают работать независимо.

## 8. Что не делать в MVP

Не делать в MVP:

- root parser приватной Haylou DB как production feature;
- cloud API Haylou без официального контракта;
- фоновый long-running SDK connection service до первого ручного успешного sync;
- поддержку всех FitCloud возможностей: watchface, notifications, weather, DFU, games;
- агрессивный reconnect loop поверх SDK.

## 9. Research path

Research можно вести отдельно:

- btsnoop через `devices/scripts/adb_bt_hci_snoop.sh`;
- APK/smali анализ `WatchComService`, `FcHealthDataManager`, `HaylouWatchBleUUIDs`;
- SQLite parser только для сравнения факта данных;
- Gadgetbridge/GloryFit как справочный источник протокола.

Research-результаты обязательно дописывать в:

- `docs/logs/2026-04-30-haylou-integration-research.md`.

## 10. Текущий implementation status от 2026-04-30

Сделано в текущей ветке:

- добавлены Maven repository/dependencies для `com.topstep.wearkit:sdk-base:3.0.2.3` и `sdk-fitcloud:3.0.2.3`;
- создан `HaylouFitCloudBridge.kt` как отдельный native helper;
- добавлен MethodChannel method `collectHaylouFitCloudMetrics`;
- добавлен Dart entrypoint `DeviceScanService.collectHaylouFitCloudMetrics(...)`;
- добавлен отдельный connector adapter `haylou_fitcloud_sdk`;
- `HAYLOU RT / LS05s` теперь рекомендует `haylou_fitcloud_sdk`, а не общий `vendor_sdk`;
- `WatchLayer` запускает Haylou SDK flow для `haylou_fitcloud_sdk` и Haylou/FitCloud/Liesheng/GloryFit/LS05 identity;
- persist Haylou SDK идёт через `sourceAdapterId = haylou_fitcloud_sdk`;
- generic BLE и Health Connect запускаются только как fallback, если SDK не дал новых строк;
- экран `WatchScreen` показывает все watch-слои, умеет переключать слой активных часов и запускать `Haylou SDK sync`;
- добавлена автопроверка watch-слоёв: saved devices -> runtime probe -> pairing при необходимости -> BLE session при необходимости -> правильный sync layer;
- кнопка общей проверки часов запускает автопроверку слоёв, затем обновляет upload/локальную диагностику;
- внутри автопроверки `refreshSelectedWard` вызывается с внутренним bypass sync-guard, иначе автоцикл сам блокирует свой sync;
- если saved devices нет, автопроверка запускает scan и auto-add только для узнаваемых watch-кандидатов, остальные BLE-устройства выбираются вручную через scan sheet;
- `flutter analyze`, `flutter test`, `./gradlew :app:compileDebugKotlin`, `./gradlew :app:assembleDebug` и `./gradlew :app:assembleRelease` проходят;
- release APK установлен на Redmi Note 8T `147734e1` поверх старой версии без удаления данных;
- приложение запускается после обновления, свежего `AndroidRuntime` crash в последнем logcat slice не найдено.

Важно:

- `sampleMode` пока не отдельное поле БД; режим отражён через sample `source` (`fitcloud_latest_health`, `fitcloud_sync:*`) и `sourceAdapterId`.
- Следующая проверка нужна на Redmi Note 8T с реальными часами: SDK может потребовать bind/login для LS05s, даже если код уже компилируется.

## 11. Definition of Done

Для этой задачи done:

- есть отдельный Haylou/FitCloud rules-файл;
- есть рабочий native/Dart entrypoint для `haylou_fitcloud_sdk`;
- WatchLayer сохраняет Haylou SDK samples отдельно от Health Connect и generic BLE;
- логи/статусы объясняют, где данные потерялись: SDK auth/connect, sync, empty samples, Health Connect export или storage dedupe;
- `flutter analyze` проходит;
- Android build проверен или явно зафиксирована причина, почему SDK dependency не подтянулась.
