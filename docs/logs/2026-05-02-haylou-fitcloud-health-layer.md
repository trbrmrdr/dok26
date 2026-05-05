# Haylou / FitCloud health-layer research

## Передача контекста

Этот файл - активный контекст задачи по данным часов Haylou/FitCloud. Перед изменениями в app/server/admin сначала читать его, затем стабильные документы:

- `docs/sdk/haylou-fitcloud.md`
- `docs/devices/inventory/haylou_watch_notes.md`
- `docs/devices/inventory/redmi_note_8t_147734e1.md`
- `app/docs/runtime-upload.md`
- `app/docs/status.md`

Текущее состояние:

- Исследование достаточно готово, чтобы начинать runtime-проверку и реализацию.
- В этой Haylou-задаче код app/server/admin пока не менялся.
- Стабильный SDK-контекст уже есть в `docs/sdk/haylou-fitcloud.md`.
- Факты по устройствам уже есть в `docs/devices/inventory/haylou_watch_notes.md` и `docs/devices/inventory/redmi_note_8t_147734e1.md`.
- Zepp и Xiaomi идут в других чатах/логах; этот файл держать строго про Haylou/FitCloud.

Главный вывод:

```text
Для Haylou RT / LS05s Health Connect нельзя считать главным production-каналом.

Haylou Fun установлен и зарегистрирован в Health Connect, но сейчас пишет туда 0 health-строк.
Основной production route должен быть L2 Haylou/FitCloud SDK -> WatchLayer -> local outbox -> server.
Health Connect остаётся fallback/diagnostic source.
```

Ближайшее действие при продолжении:

1. Запустить live Haylou/FitCloud SDK sync на `Redmi Note 8T / 147734e1` для `HAYLOU RT / LS05s`.
2. Проверить, может ли наш SDK bridge подключиться, пока Haylou Fun держит текущую GATT-сессию.
3. Если SDK connect/auth падает, решить: Watch Guard становится primary companion для этих часов или Haylou Fun остаётся companion, а мы используем только fallback.
4. После первого runtime-результата расширять `HaylouFitCloudBridge.kt` только в направлении, подтверждённом устройством.

## Цель

Сделать надёжный канал данных для приложения опеки над пожилыми людьми:

- часы Haylou дают реальные health/event данные на телефон;
- Watch Guard сначала сохраняет данные локально;
- upload отправляет данные на сервер;
- админка/опекун видит свежесть, источник, батарею, пульс/SpO2/шаги и отсутствие данных как отдельный тревожный сигнал.

## Устройство

- phone: `Redmi Note 8T`
- serial: `147734e1`
- Android: `10`, SDK `29`, MIUI `V12`
- root: `su` работает, `adb root` не работает
- companion app: `Haylou Fun`
- companion package: `com.yingsheng.hayloufun`
- companion version, проверено live: `V3.7.5`, `versionCode=248`, `targetSdk=35`
- watch marketing name: `HAYLOU RT`
- watch project/model code: `LS05s`
- watch BLE address: `20:1B:88:F8:99:F4`
- firmware из предыдущего capture: `V21.01.004.2.1.1.3.51`
- battery из предыдущего app state: `95`
- recent HR из предыдущего app state: `104`
- OEM tag из предыдущего app state/token: `LIESHENG`

Raw captures должны оставаться вне git: `docs/devices/captures/` или `/tmp`.

## Прочитанные документы

- `docs/README_START.md`
  - подтвердил, что task logs живут в `docs/logs`;
  - стабильные SDK-выводы после задачи переносятся в `docs/sdk/`;
  - device facts после задачи переносятся в `docs/devices/`.
- `docs/sdk/haylou-fitcloud.md`
  - текущие стабильные правила и статус Haylou/FitCloud SDK.
- `docs/devices/README.md`
  - device-lab workflow и правило не коммитить captures.
- `docs/devices/inventory/haylou_watch_notes.md`
  - identity часов, форма локального хранилища Haylou Fun и Health Connect gap.
- `docs/devices/inventory/redmi_note_8t_147734e1.md`
  - факты rooted-телефона и предыдущие Haylou/Mi Fitness выводы.
- `app/docs/runtime-upload.md`
  - local-first outbox, source app version rules, модель partial samples для Health/BLE/SDK.
- `app/docs/status.md`
  - Haylou/FitCloud bridge есть, но нужен live runtime check.
- `app/lib/core/sync/connector_adapter.dart`
  - `haylou_fitcloud_sdk` является отдельным adapter, не Health Connect.
- `app/android/app/src/main/kotlin/com/example/watch_guard_flutter/HaylouFitCloudBridge.kt`
  - текущий native FitCloud SDK bridge.
- `app/android/app/src/main/kotlin/com/example/watch_guard_flutter/HealthConnectBridge.kt`
  - текущий Health Connect L1 bridge.

## Проверенные внешние источники

- FitCloudPro SDK Android repo: `https://github.com/htangsmart/FitCloudPro-SDK-Android`
- FitCloud scan wiki: `https://github-wiki-see.page/m/htangsmart/FitCloudPro-SDK-Android/wiki/02.Scan-device`
- Haylou RT / LS05S product spec: `https://haylou.info/rt-ls05s.html`
- Haylou Fun privacy policy: `https://ls-app-file.haylou.com/private/index.html`
- Google Health Connect help: `https://support.google.com/android/answer/12201227?hl=en`

## Текущие факты

- Haylou Fun установлен и может владеть транспортом часов.
- Live `dumpsys bluetooth_manager` показывал `com.yingsheng.hayloufun` как GATT client, подключенный к `20:1B:88:F8:99:F4`.
- Manifest Haylou Fun содержит Health Connect компоненты:
  - `androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE`;
  - `androidx.health.platform.client.ACTION_BIND_SDK_SERVICE`.
- Haylou Fun декларирует Health Connect permissions для heart rate, steps, exercise, sleep, speed, distance, calories и weight.
- Haylou Fun зарегистрирован в Health Connect `ApplicationInfo` как `com.yingsheng.hayloufun / Haylou Fun`.
- Aggregate-проверка Health Connect DB от `2026-05-02` показала:
  - `com.yingsheng.hayloufun`: `0` строк в `IntervalData`, `SeriesData`, `SampleData`;
  - `com.xiaomi.wearable`: строки есть;
  - `com.huami.watch.hmwatchmanager`: строки есть.
- Значит текущий Haylou gap - это `Haylou Fun -> Health Connect`, а не `Watch Guard -> Health Connect`.
- Предыдущие root-факты по Haylou Fun DB показывают, что реальные данные внутри Haylou Fun есть:
  - `HEART_RATE_DATA_ENTITY`;
  - `STEP_DATA_ENTITY`;
  - `SPORT_ENTITY`;
  - `SLEEP_DATA_ENTITY`;
  - `SP_O2_ENTITY`;
  - `STRESS_ENTITY`.
- Чтение приватной SQLite/root-базы Haylou Fun допустимо только для исследования и сравнения. В production runtime это запрещено.

## SDK-выводы

Практичный доступный SDK route - FitCloudPro SDK Android от `htangsmart` / TopStep.

Текущая интеграция в проекте:

- Android Gradle подключает:
  - `com.topstep.wearkit:sdk-base:3.0.2.3`;
  - `com.topstep.wearkit:sdk-fitcloud:3.0.2.3`.
- Native helper: `HaylouFitCloudBridge.kt`.
- MethodChannel method: `collectHaylouFitCloudMetrics`.
- Dart entrypoint: `DeviceScanService.collectHaylouFitCloudMetrics(...)`.
- Adapter id: `haylou_fitcloud_sdk`.
- Текущий bridge уже пробует:
  - `FcSDK.Builder`;
  - `connector.connect(...)`;
  - `batteryAbility.requestBattery()`;
  - `settingsFeature().requestLatestHealthData()`;
  - `dataFeature().syncData()`;
  - parsing `STEP`, `TODAY_TOTAL_DATA`, `HEART_RATE`, `HEART_RATE_MEASURE`, `OXYGEN`, `OXYGEN_MEASURE`.

Полезные SDK-методы, которые ещё не полностью покрыты:

- Scan:
  - `fcSDK.scanner.scan(...)`;
  - SDK фильтрует FitCloud devices по company IDs `0x5448`, `0x4254`, `0x5A54`.
- Battery:
  - `batteryAbility.requestBattery()`;
  - `batteryAbility.observeBattery()`;
  - `batteryAbility.isSupportObserve()`.
- Быстрый latest:
  - `settingsFeature().requestLatestHealthData()`.
  - Важно: SDK docs говорят, что это последнее измерение на устройстве, а не значения, полученные нашим `openHealthRealTimeData`.
- История:
  - `dataFeature().syncData()`;
  - `syncData(priority)`;
  - `syncItem(type)`;
  - `observerSyncState()`;
  - `isSyncing()`.
- Manual/realtime measurement:
  - `dataFeature().openHealthRealTimeData(healthType)`;
  - `dataFeature().openHealthRealTimeData(healthType, minute)`.
- ECG realtime, если устройство поддерживает:
  - `dataFeature().openEcgRealTimeData()`.

Важные SDK data types:

- `STEP = 1`
- `SLEEP = 2`
- `HEART_RATE = 3`
- `OXYGEN = 4`
- `BLOOD_PRESSURE = 5`
- `RESPIRATORY_RATE = 6` - deprecated/no device support в docs
- `ECG = 7`
- `GPS = 10`
- `SPORT = 16`
- `TEMPERATURE = 17`
- `PRESSURE = 18`
- `GAME = 19`
- `HEART_RATE_MEASURE = 131`
- `OXYGEN_MEASURE = 132`
- `BLOOD_PRESSURE_MEASURE = 133`
- `RESPIRATORY_RATE_MEASURE = 134` - deprecated/no device support в docs
- `TEMPERATURE_MEASURE = 145`
- `PRESSURE_MEASURE = 146`
- `HEART_RATE_RESTING = 254`
- `TODAY_TOTAL_DATA = 255`

Важные SDK parsed model fields:

- `FcHeartRateData(timestamp, heartRate)`
- `FcOxygenData(timestamp, oxygen)`
- `FcStepData(timestamp, step, distanceKm, caloriesKcal, sportDurationMinutes)`
- `FcTodayTotalData(timestamp, step, distanceMeters, calorie, deepSleepMinutes, lightSleepMinutes, heartRate, deltaStep, deltaDistance, deltaCalorie, sportDurationMinutes)`
- `FcSleepData(timestamp, items, isSupportSleepNap)`, вместе с `SleepCalculateHelper.calculate(...)`
- `FcBloodPressureData(timestamp, sbp, dbp)`
- `FcBloodPressureMeasureData(timestamp, sbp, dbp, heartRate)`
- `FcTemperatureData(timestamp, body, wrist)`
- `FcPressureData(timestamp, pressure)`
- `FcSportData(timestamp, type, durationSeconds, distanceKm, distanceMeters, caloriesKcal, steps, items, sportId, displayConfigs)`
- `FcGpsData` через `toGps()`
- `FcEcgData(timestamp, samplingRate, items)`
- `FcHealthDataResult(heartRate, oxygen, diastolicPressure, systolicPressure, respiratoryRate, temperatureWrist, temperatureBody, pressure)`

## Рабочая модель

Целевой production route для Haylou:

```text
HAYLOU RT / LS05s
  -> BLE
  -> Watch Guard Android native FitCloud SDK bridge
  -> WatchLayer
  -> local SQLite/outbox
  -> /api/mobile/health/chunks
  -> admin / caregiver surfaces
```

Fallback/diagnostic routes:

```text
L1: Haylou Fun -> Health Connect -> Watch Guard
L2 generic: Android BLE/GATT standard characteristics
L3 research: root pull of Haylou Fun private DB / logcat / HCI snoop
```

Эти источники нельзя смешивать:

- `haylou_fitcloud_sdk`
- `android_health_layer` / `android_health_background`
- `android_ble_metrics`
- `internal_app` / root research

Каждый sample должен сохранять source adapter, source package/label когда известны, measurement time, read time и upload time.

## Риски и неизвестные

- FitCloud SDK может не подключиться, пока Haylou Fun владеет активной GATT-сессией.
- Часы могут требовать bind/login через SDK до разрешения history sync.
- `bindOrLogin=false` с default user profile может быть недостаточным для LS05s history reads.
- Если Watch Guard становится primary companion, пользователю может понадобиться отвязать часы от Haylou Fun или сделать factory reset/rebind.
- Набор health features зависит от устройства; у LS05s подтверждены heart-rate и accelerometer, поэтому SpO2/sleep/stress нужно доказывать runtime-проверкой.
- Blood pressure/temperature/ECG - SDK-wide возможности, не гарантированные для Haylou RT / LS05s.
- Health Connect export в Haylou Fun может быть закрыт account/region/third-party setting/app flag и сейчас даёт 0 строк на rooted-телефоне.
- Private Haylou Fun DB содержит sensitive tokens/user data; raw dumps нельзя коммитить.

## Что нельзя ломать

- Xiaomi/Mi Fitness Health Connect route должен остаться рабочим.
- Zepp/Amazfit Health Connect route и выводы Zepp task нельзя перезаписывать.
- Existing local-first outbox/upload model должен остаться intact.
- В release нельзя создавать fake/demo health rows.
- Нельзя читать `/data/user/0/com.yingsheng.hayloufun` из production.
- Нельзя маркировать Haylou SDK data как Health Connect data.
- Existing source app version/package rules должны сохраниться.

## План работ

### Фаза 1 - Live SDK validation

1. Установить/запустить текущий Watch Guard build на `147734e1`.
2. Выбрать/спарить `HAYLOU RT / LS05s` по известному MAC `20:1B:88:F8:99:F4`.
3. Запустить foreground Haylou/FitCloud sync.
4. Снять runtime logs вокруг:
   - SDK init;
   - connect state;
   - battery;
   - latest health;
   - history sync;
   - fallback path.
5. Если SDK падает из-за того, что Haylou Fun владеет connection:
   - один раз закрыть/force-stop Haylou Fun для теста;
   - повторить SDK sync;
   - зафиксировать, возможна ли параллельная работа двух companion-приложений.
6. Если SDK падает на auth/bind:
   - сравнить с FitCloud sample bind flow;
   - тестировать `bindOrLogin=true` только если готовы владеть watch binding.

### Фаза 2 - Расширение native bridge

1. Добавить feature probe в `HaylouFitCloudBridge`:
   - device info;
   - supported features;
   - current connector state;
   - readable sync types.
2. Добавить `syncItem(type)` для контролируемого чтения:
   - сначала HR, SpO2, steps, today total;
   - потом sleep/sport/GPS, если поддерживаются.
3. Добавить `openHealthRealTimeData(...)` для manual check:
   - HR;
   - SpO2, если поддерживается;
   - pressure/temp только если feature probe подтверждает.
4. Добавить `observeBattery()` только если стабильно в background; иначе оставить polling.
5. Возвращать `sdkReadAtIso` / `sampleMode` / `syncType` в native map для диагностики.

### Фаза 3 - Persistence и contracts

1. Сохранять Haylou samples как partial samples:
   - vitals: HR, SpO2, battery;
   - metrics: steps, calories, distance, sleep summary, activity duration по мере поддержки.
2. `measuredAtIso` брать из SDK timestamp; read time не использовать как measurement time.
3. Dedupe по `ward/device/sourceAdapterId/measuredAtIso/metric`.
4. Не копировать старый latest HR в свежие steps-only rows.
5. Если серверной схеме нужны новые metric keys, обновлять оба места:
   - `server/schema.watch_guard_mvp.sql`;
   - отдельный идемпотентный migration script рядом в `server/`.

### Фаза 4 - Поведение для опекуна/product

1. Показывать source status в Watch UI:
   - Haylou SDK connected/synced/empty/failed;
   - Health Connect fallback rows present/absent;
   - Haylou Fun installed/connected как диагностика.
2. Добавить caregiver-relevant alerts/rules:
   - нет данных часов N минут;
   - часы отключены;
   - низкая батарея;
   - HR вне заданного диапазона;
   - SpO2 ниже заданного порога, если доступен;
   - низкая активность/no movement window;
   - sleep/night activity anomalies, если доступны.
3. Формулировки держать немедицинскими: safety/wellness monitoring, не medical diagnosis.

### Фаза 5 - Device-lab validation

1. Повторять Health Connect aggregate counts после изменений Haylou Fun third-party sync settings.
2. Root DB использовать только для сравнения, есть ли в Haylou Fun более новые данные, чем в нашем SDK path.
3. Logcat и HCI snoop использовать только если SDK connect/sync остаётся заблокирован.
4. Стабильные выводы переносить в `docs/sdk/haylou-fitcloud.md` и `docs/devices/inventory/*`.

## Acceptance criteria

- Health Connect может быть выключен или пуст, а Watch Guard всё равно получает реальные Haylou samples через `sourceAdapterId=haylou_fitcloud_sdk`.
- Хотя бы один реальный sample сохранён локально и отправлен в `/api/mobile/health/chunks`.
- Saved sample source явно говорит `Haylou FitCloud SDK`, а не Health Connect.
- UI показывает, находится SDK sync в состоянии connected, empty, failed или fresh.
- Если SDK заблокирован текущей Haylou Fun binding-схемой, приложение объясняет нужное действие, а не молча уходит в fallback навсегда.
- Raw root captures и private tokens не коммитятся.
- Xiaomi и Zepp logs/routes не затронуты.

## Журнал действий

### 2026-05-02

- Создан log-файл задачи.
- Исследование готово для начала runtime/device work.
- Следующий шаг: запустить SDK sync на rooted Redmi/Haylou pair и записать точный результат.

### 2026-05-03

- Пользователь попросил перевести log на русский язык и продолжать работу с обязательной фиксацией контекста в logs.
- Log переведён на русский; дальше все результаты по Haylou/FitCloud дописывать в этот файл.
- Live-проверка состояния `147734e1`:
  - подключены два телефона: `147734e1 / Redmi Note 8T` и `V4OFKZOJ6TJVLV69 / POCO X6 Pro`;
  - Watch Guard установлен на `147734e1`: `versionName=1.0.1`, `versionCode=34`, `targetSdk=35`, `lastUpdateTime=2026-05-02 19:47:34`;
  - Haylou Fun установлен: `versionName=V3.7.5`, `versionCode=248`, `targetSdk=35`;
  - root через `su` работает;
  - Haylou Fun сейчас держит GATT client connection к `20:1B:88:F8:99:F4`;
  - Watch Guard process запущен;
  - Haylou Fun process запущен;
  - Watch Guard имеет runtime permissions для Bluetooth/location/body sensors/activity/background location;
  - Watch Guard prefs сейчас не настроены на Haylou: `selectedAdapterId=vendor_sdk`, `activeDeviceId=null`, `connectedDevices=[]`, `deviceBinding=null`;
  - последний Health Connect source в Watch Guard prefs: `Mi Fitness / com.xiaomi.wearable`, не Haylou.
- Вывод: перед реальным Haylou SDK sync нужно сначала выбрать/создать Haylou binding в Watch Guard или добавить отдельный диагностический запуск SDK по MAC. Текущий установленный app state сам Haylou SDK sync не запустит, потому что активных часов нет.
- Локально найден свежий APK `watch_guard-android-2026-05-03_00-10.apk` с `versionCode=46`, но установка поверх текущего приложения через `adb install -r` не прошла: подписи APK не совпадают (`INSTALL_FAILED_UPDATE_INCOMPATIBLE`). Приложение не удалялось, чтобы не потерять состояние.
- Собрана debug-сборка из `app/` через `/Users/trbrmrdr/Library/Flutter/bin/flutter build apk --debug`; сборка успешна.
- Установлен `app/build/app/outputs/flutter-apk/app-debug.apk` на `147734e1`; после установки Watch Guard показывает `versionCode=46`, `versionName=1.0.1`, `lastUpdateTime=2026-05-03 00:16:49`.
- После запуска v46 UI открылся; системный диалог установки больше не блокирует экран.
- Текущий экран Watch Guard показывает:
  - `pulse 78`, `steps 6`, данные примерно `50 мин назад`;
  - сервер/очередь в состоянии `ожидает`;
  - активный источник: `Без выбранной SDK-интеграции. Системный Health Connect может работать отдельно.`;
  - подсказка приложения подтверждает ожидаемую архитектуру: для Haylou и Zepp используются SDK-интеграции, когда они уже сохранены в приложении.
- Вывод обновлён: приложение v46 работоспособно на Redmi, но Haylou SDK всё ещё не активирован из-за отсутствия сохранённой привязки часов в Watch Guard. Следующий шаг - пройти UI-привязку Haylou или добавить диагностический SDK-запуск по известному MAC `20:1B:88:F8:99:F4`.
- Для live-проверки создана диагностическая привязка Watch Guard:
  - `deviceId=20:1B:88:F8:99:F4`;
  - `adapterId=haylou_fitcloud_sdk`;
  - `watchModel=HAYLOU RT / LS05s`;
  - `companionApp=Haylou Fun / com.yingsheng.hayloufun`.
  - Перед изменением prefs сделан backup `FlutterSharedPreferences.xml.bak_haylou_diag` внутри data-директории приложения на телефоне.
- Первый реальный foreground `Sync Haylou SDK` на v46:
  - `Haylou FitCloud SDK start` был вызван для `...:99:F4`;
  - FitCloud SDK вернул `status=failed`, `samples=0`;
  - причина: `TimeoutException: The source did not signal an event for 25000 milliseconds`;
  - generic BLE fallback нашёл только battery sample с `battery 0%`, пригодных vitals/steps нет;
  - Health Connect fallback вернул `Mi Fitness / com.xiaomi.wearable`, `pulse 78`, `steps 177`.
- Важный продуктовый риск, найденный live-тестом:
  - до исправления Haylou foreground-flow сохранял Health Connect fallback от `Mi Fitness` под `deviceId=20:1B:88:F8:99:F4`;
  - device state получал `sourceAdapterId=android_health_layer`, но `syncState=haylou_fitcloud_sdk_saved`;
  - UI/notification могли звучать как успешное обновление Haylou SDK, хотя реальные строки пришли из Xiaomi/Mi Fitness;
  - для приложения опекуна это недопустимо: данные другого vendor route нельзя показывать как данные Haylou-часов.
- Внесена защита в код:
  - `WatchDeviceRules.isHaylouFitCloudHealthSource(...)` принимает только Haylou/FitCloud Health Connect source (`com.yingsheng.hayloufun`, `Haylou`, `FitCloud`, `YingSheng`);
  - foreground Haylou-flow в `watch_layer.dart` отклоняет Health Connect fallback, если source не Haylou/FitCloud;
  - background Haylou-flow в `background_runtime.dart` делает такую же проверку;
  - foreground sync-state теперь различает `haylou_fitcloud_sdk_saved`, `haylou_generic_ble_saved`, `haylou_health_fallback_saved`, `haylou_fallback_empty`, а не называет любой fallback SDK-success.
- Проверка исправления:
  - `dart format` выполнен для изменённых Dart-файлов;
  - `flutter test test/watch_diagnostics_test.dart` прошёл: `4/4`;
  - debug APK пересобран и установлен на `147734e1`, `versionCode=46`, `lastUpdateTime=2026-05-03 00:31:34`;
  - повторный `Sync Haylou SDK` снова дал FitCloud SDK timeout на 25 секунд;
  - новый лог показал: `Health Connect fallback найден, но источник Mi Fitness / com.xiaomi.wearable не относится к Haylou/FitCloud; данные не сохраняем под Haylou device`;
  - новый device state: `sourceAdapterId=haylou_fitcloud_sdk`, `syncState=haylou_fallback_empty`, rows от Mi Fitness больше не сохраняются под Haylou при этом sync.
- В локальной тестовой SQLite на `147734e1` остались старые ошибочные строки, созданные до исправления (`android_health_layer / Mi Fitness` под Haylou device). Они зафиксированы как pre-fix артефакт проверки; новые sync после исправления их не добавляет.
- Текущий runtime-вывод:
  - Watch Guard может создать Haylou SDK binding и вызвать FitCloud SDK bridge;
  - FitCloud SDK пока не проходит connect/auth/sync на этих часах в текущей среде, вероятно из-за transport ownership/binding состояния Haylou Fun или из-за неверного `bindOrLogin=false` режима;
  - Health Connect для Haylou нельзя использовать без фильтра по source package;
  - следующий live-шаг: протестировать FitCloud connect при остановленном Haylou Fun и/или добавить отдельный диагностический режим `bindOrLogin=true`/feature probe с явным статусом pairing/auth.
- Дополнительный live-тест с попыткой остановить Haylou Fun:
  - выполнен `force-stop com.yingsheng.hayloufun`;
  - процесс Haylou Fun/notification service быстро появился снова;
  - Bluetooth dump перед sync показал `DISCONNECTED 20:1b:88:f8:99:f4 reason=22`, то есть хотя бы кратковременно transport был освобождён;
  - повторный FitCloud SDK sync снова завершился `TimeoutException` через 25 секунд, `samples=0`;
  - после SDK-timeout generic BLE смог выполнить `BluetoothGatt connect`, `discoverServices`, `MTU=247`, включить notification на `00002a37-0000-1000-8000-00805f9b34fb`;
  - generic BLE всё равно нашёл только `battery 0%`, без HR/SpO2/steps payload;
  - Health Connect fallback снова вернул `Mi Fitness / com.xiaomi.wearable` и был корректно отклонён новой защитой.
- Обновлённый вывод после этого теста:
  - проблема не выглядит как полная невозможность BLE-connect к часам: generic GATT открывается;
  - более вероятные причины FitCloud SDK timeout: неверный режим `bindOrLogin=false`, отсутствие сохранённой SDK binding/auth-сессии, конфликт с автозапускающимся Haylou Fun service или несовпадение FitCloud SDK device identity ожиданий для LS05s;
  - следующий кодовый шаг должен быть диагностическим, а не production-расширением: добавить явный режим SDK probe (`connect bindOrLogin=true/false`, connector state timeline, battery/latestHealth/history отдельно) и логировать, на каком именно этапе FitCloud SDK молчит.
- Пользователь уточнил правило ведения разработки:
  - мы ведём полные logs устройств и SDK/Health слоёв так, чтобы позже можно было давать точечные задачи по Haylou/Xiaomi/Zepp без потери контекста;
  - log-система должна сохранять связку `SDK layer -> active task log -> device inventory -> app/server implementation`;
  - для этого добавлен общий вход `docs/sdk/README.md`;
  - `docs/README_START.md` теперь явно направляет задачи по часам через `docs/sdk/README.md`;
  - стабильный live-статус Haylou перенесён в `docs/sdk/haylou-fitcloud.md`.

## План с правками пользователя

1. Сохранить систему восстановления контекста:
   - `docs/README_START.md` - главный вход;
   - `docs/sdk/README.md` - правила SDK/Health слоёв;
   - `docs/sdk/*.md` - стабильные SDK-контракты;
   - `docs/logs/*health-layer.md` - активная история live-задач;
   - `docs/devices/inventory/*.md` - факты устройств.
2. Для каждого vendor route держать отдельные source ids и не смешивать fallback:
   - Haylou/FitCloud;
   - Zepp/Amazfit;
   - Xiaomi/Mi Fitness;
   - generic BLE;
   - Health Connect.
3. Для каждого live-теста сразу писать:
   - какая сборка установлена;
   - какой телефон/часы/MAC;
   - какой SDK method вызван;
   - какой source package реально вернул данные;
   - что сохранилось в local DB/outbox;
   - что отклонено как чужой источник.
4. Следующая Haylou-разработка:
   - добавить diagnostic FitCloud probe;
   - проверить `bindOrLogin=false` и `bindOrLogin=true`;
   - писать connector state timeline;
   - отдельно логировать battery/latestHealth/history;
   - не расширять production persistence, пока SDK не вернул реальные Haylou samples.
5. После подтверждения:
   - стабильное правило переносить из этого log в `docs/sdk/haylou-fitcloud.md`;
   - устройство/firmware/companion status переносить в `docs/devices/inventory/`;
   - app/runtime детали переносить в `app/docs/`;
   - серверные изменения фиксировать в `server/docs/` и SQL/migration по правилу `README_START`.
