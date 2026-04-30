# 2026-04-30 Haylou Integration Research Log

Purpose: continue Haylou / HAYLOU RT LS05s integration research after context loss.

## Current Architecture Constraints

- Keep watch logic inside `WatchLayer`.
- Do not mix source channels:
  - L1: `android_health_layer` / Health Connect.
  - L2: `android_ble_metrics` / direct BLE collector.
  - L2 SDK: `haylou_fitcloud_sdk` / FitCloud SDK collector.
  - L3: `internal_app` / companion-app research only.
- Real health/watch samples must go through local storage/outbox before upload.
- No production code should depend on root access or private companion-app databases.
- Task-specific rules now live in `docs/rules/04_haylou_fitcloud_sdk_rules.md`.

## Files Checked In This Session

- Rules:
  - `docs/rules/00_app_architecture_rules.md`
  - `docs/rules/03_app_upload_phase_rules.md`
- Current app flow:
  - `app/lib/core/layers/watch_layer.dart`
  - `app/lib/core/services/device_scan_service.dart`
  - `app/android/app/src/main/kotlin/com/example/watch_guard_flutter/HealthConnectBridge.kt`
  - `app/android/app/src/main/kotlin/com/example/watch_guard_flutter/MainActivity.kt`
  - `app/lib/core/runtime/runtime_data_core.dart`
  - `app/lib/core/sync/connector_adapter.dart`
  - `app/lib/core/services/device_lab_service.dart`
- Device notes and captures:
  - `devices/inventory/haylou_watch_notes.md`
  - `devices/inventory/redmi_note_8t_147734e1.md`
  - `devices/captures/2026-04-30_haylou_health_check_147734e1/*`
  - `devices/captures/2026-04-30_healthconnect_db_147734e1/healthcore.db`

## Confirmed Device Facts

- Phone: Redmi Note 8T, Android 10 / API 29, serial `147734e1`.
- Root: `su` works; `adb root` does not.
- Watch: `HAYLOU RT`, model/project `LS05s`.
- BLE address: `20:1B:88:F8:99:F4`.
- Firmware: `V21.01.004.2.1.1.3.51`.
- Companion app: `Haylou Fun`, package `com.yingsheng.hayloufun`, version `V3.7.5`.
- Haylou Fun has an active GATT connection to the watch in Bluetooth dumps.

## Haylou Local Data Status

Fresh capture `devices/captures/2026-04-30_haylou_health_check_147734e1/haylou_sqlite_summary.txt` shows Haylou Fun local DB contains real data:

- `HEART_RATE_DATA_ENTITY`: 17 rows.
- `STEP_DATA_ENTITY`: 17 rows.
- `SPORT_ENTITY`: 2 rows.
- `SLEEP_DATA_ENTITY`: 1 row.
- `SP_O2_ENTITY`: 1 row.
- Latest heart-rate day has 144 slots; steps have 24 slots.

Meaning: the watch and Haylou Fun are producing/storing data. The problem is not "no data from watch".

## Health Connect Status

`Haylou Fun` declares Health Connect permissions and activities:

- Activity: `com.leisheng.module_mine.ui.activity.SyncToGoogleHealthActivity`.
- Service: `androidx.health.platform.client.impl.sdkservice.HealthDataSdkService`.
- Permissions include `WRITE_HEART_RATE`, `WRITE_STEPS`, `WRITE_SLEEP`, `WRITE_EXERCISE`, `WRITE_DISTANCE`, `WRITE_TOTAL_CALORIES_BURNED`.

But copied Health Connect DB says Haylou has zero rows:

- `ApplicationInfo` includes `com.yingsheng.hayloufun` / `Haylou Fun`.
- `IntervalData` rows from Haylou: `0`.
- `SeriesData` rows from Haylou: `0`.
- `SampleData` rows from Haylou: `0`.
- Records from Zepp and Mi Fitness do exist in the same DB.

Conclusion: current gap is `Haylou Fun -> Health Connect`, not `Health Connect -> our app`.

Repeatable check added:

- Script: `devices/scripts/sqlite_healthconnect_summary.sh`
- Saved output for current capture: `devices/captures/2026-04-30_healthconnect_db_147734e1/healthconnect_summary.txt`
- Verification: script runs successfully against `devices/captures/2026-04-30_healthconnect_db_147734e1/healthcore.db`.
- Current source counts:
  - Zepp has Health Connect rows.
  - Mi Fitness has Health Connect rows.
  - Haylou Fun is registered in `ApplicationInfo`, but still has `0` rows in `IntervalData`, `SeriesData`, and `SampleData`.

## APK Findings

APK inspected from:

- `devices/captures/2026-04-12_redmi_note_8t_147734e1/pulled/hayloufun_base.apk`
- Decoded locally to `/tmp/dok26_haylou_apktool` using apktool.

Important APK contents:

- Kotlin module: `sdk-fitcloud_release`.
- Native library: `libICBleProtocol.so`.
- Haylou service: `com.liesheng.haylou.service.watch.WatchComService`.
- Protocol helper classes under `com.yingsheng.protocol.*`.
- Health Connect manager: `com.liesheng.haylou.manager.HealthConnectManager`.

`HealthConnectManager` has methods:

- `insertHeartRate(HeartRateDataTable)`
- `insertHeartRateOriginalList(List)`
- `insertStepTable(StepDataTable)`
- `insertStepOriginalList(List)`
- `insertSleep(SleepDataTable)`
- `insertSportData(SportTable)`
- `insertWeight(time, weight)`

`insertRecords(...)` calls were found inside those manager coroutine classes. So Haylou Fun really contains a Health Connect export implementation.

Resource strings say Haylou Fun supports sharing workout, track, heart rate, steps, distance, and blood oxygen to Health Connect.

## Health Connect Export Gate Found

Haylou Fun does not write to Health Connect merely because it has Android permissions in the manifest. Its export path is gated by an internal app flag:

- `HealthConnectManager.D()` reads preference key `is_bind_google_health` with default `false`.
- Every public export method checked so far calls `D()` and returns early if the flag is false:
  - `insertHeartRate(...)`
  - `insertHeartRateOriginalList(...)`
  - `insertStepTable(...)`
  - `insertStepOriginalList(...)`
  - `insertSleep(...)`
  - `insertSportData(...)`
  - `insertWeight(...)`
- `SyncToGoogleHealthActivity` requests all Health Connect write permissions, then writes `is_bind_google_health=true/false` depending on whether the granted permission set contains all required Health Connect permissions.
- `ThirdServiceActivity` opens `SyncToGoogleHealthActivity`, so the user-facing path is likely inside Haylou Fun's third-party service / sync settings.

Practical meaning:

- Current capture is consistent with `is_bind_google_health=false`, failed permission binding, or no post-bind export refresh.
- To make the L1 path work, the user must bind Haylou Fun to Health Connect inside Haylou Fun and then trigger a watch/app data refresh.
- Our app cannot force Haylou Fun to export; it can only read rows once Haylou Fun has actually inserted them into Health Connect.

## Current App Code Status

- `WatchLayer.refreshSelectedWard()` currently runs two Android collectors for real devices:
  - `collectSystemHealthMetrics(...)` -> `android_health_layer`.
  - `collectBleMetrics(...)` -> `android_ble_metrics`.
- `HealthConnectBridge` reads latest Health Connect heart rate, SpO2, and steps by source attribution.
- `MainActivity.beginBleMetricsCollection(...)` reads standard Battery / Heart Rate / PulseOx GATT characteristics and tries a generic vendor heuristic.
- There is no Haylou-specific protocol implementation yet.
- `VendorSdkAdapter` is marked `productionReady`, but the implementation is still generic BLE, not the Haylou/FitCloud protocol.

Small runtime diagnostic added:

- `app/lib/core/layers/watch_layer.dart`
  - if active device identity looks like Haylou / Haylou Fun / Liesheng / GloryFit and both collectors return no useful metrics, sync message now explains that Haylou Fun must export to Health Connect first.
- `app/lib/core/state/app_controller.dart`
  - Health Connect status now has Haylou-specific text when Health Connect is missing or ready but no packet has arrived.
- `app/lib/features/screens/watch_screen.dart`
  - system-only Health Connect helper text now mentions both Mi Fitness and Haylou Fun.
- This is only UX/diagnostic work. It does not add a fake Haylou source and does not mix private Haylou DB data into production L1.
- Verification: `/Users/trbrmrdr/Library/Flutter/bin/flutter analyze` passes with `No issues found`.

## Integration Options

1. Health Connect L1 path.
   - Best production path if user can make Haylou Fun export.
   - Needs UX/diagnostic support to show: Haylou registered but has zero Health Connect rows.
   - Current capture proves this path is configured in APK but not producing rows.

2. Direct BLE L2 path.
   - Production-feasible but needs Haylou/FitCloud protocol work.
   - Standard GATT is not enough for HAYLOU RT / LS05s.
   - Need Bluetooth HCI snoop while Haylou Fun refreshes heart rate / steps / SpO2.
   - APK points to `sdk-fitcloud_release`, `libICBleProtocol.so`, and `com.yingsheng.protocol.*`.
   - External reference: Gadgetbridge documents Haylou watches as using the GloryFit protocol, and GloryFit support includes activity sync for steps, heart rate, SpO2, and sleep. This supports using Gadgetbridge/GloryFit protocol work as a research reference, but it still needs LS05s validation with our own btsnoop capture.

3. Internal companion L3 path.
   - Useful for research and debug on rooted test phone.
   - Can parse Haylou SQLite tables and push normalized samples to our local outbox.
   - Not valid for production because normal Android apps cannot read another app's private DB.

4. Vendor cloud/private API.
   - APK contains backend hints such as `haylou-fun.appspot.com`.
   - Not preferred for production without official API/terms and auth contract.

## Next Concrete Steps

1. On the test phone, manually open Haylou Fun third-party sync settings:
   - find the screen labelled like `Sync to Health Connect`, Google Health, or third-party service;
   - grant all Health Connect write permissions;
   - refresh/pull watch data in Haylou Fun;
   - re-run `adb_haylou_root_pull.sh` and `sqlite_healthconnect_summary.sh`.
2. If keeping L1 path:
   - add a user-visible diagnostic in WatchLayer/WatchScreen: "Haylou Fun is registered in Health Connect but has not written data yet".
3. If pursuing L2 path:
   - run `devices/scripts/adb_bt_hci_snoop.sh 147734e1 enable`;
   - refresh Haylou Fun heart rate / steps / SpO2;
   - pull the btsnoop file;
   - map write/notify characteristics and payloads against `WatchComService` / `WatchControlHelper`.
4. If pursuing L3 research path:
   - build a local parser for copied Haylou SQLite only;
   - normalize HR 144-slot days, step 24-slot days, SpO2, sleep, sport HR samples;
   - keep it outside production runtime.

## External References Checked

- Gadgetbridge Haylou page: `https://gadgetbridge.org/gadgets/wearables/haylou/`
  - says Haylou watches use the GloryFit protocol and that unlisted devices can be tried as unsupported gadgets.
- Gadgetbridge GloryFit page: `https://gadgetbridge.org/gadgets/wearables/gloryfit/`
  - documents implemented activity sync features: steps, heart rate, SpO2, sleep.
- Haylou FAQ: `https://haylou.com/ar/pages/faqs`
  - documents Haylou Fun as the required app and states heart-rate / blood-oxygen curves live in Haylou Fun.

## Current Working Conclusion

For HAYLOU RT / LS05s, do not assume Health Connect currently works just because Haylou Fun asks for Health Connect permissions. In the current 2026-04-30 capture, Haylou data exists in Haylou Fun SQLite, while Health Connect has zero Haylou records. The first production attempt should be L1 diagnostics and Haylou Fun export setup; the reliable non-root path after that is a Haylou-specific BLE protocol adapter, not the current generic GATT reader.

## FitCloud SDK Direction

User decision: integrate Haylou SDK path.

Task rules added:

- `docs/rules/04_haylou_fitcloud_sdk_rules.md`

FitCloud SDK repository checked:

- `https://github.com/htangsmart/FitCloudPro-SDK-Android`
- Current cloned research path: `/tmp/dok26_fitcloud_sdk`
- SDK shows version `3.0.2` local AARs and remote dependency examples `com.topstep.wearkit:sdk-base:3.0.2.3`, `com.topstep.wearkit:sdk-fitcloud:3.0.2.3`.
- The sample initializes `FcSDK.Builder(...)`, then uses `fcSDK.connector.connect(...)`.
- Historical sync API: `connector.dataFeature().syncData()`, emits `FcSyncData`.
- Relevant data types in sample:
  - `FcSyncDataType.STEP -> data.toStep()`
  - `FcSyncDataType.TODAY_TOTAL_DATA -> data.toTodayTotal()`
  - `FcSyncDataType.HEART_RATE / HEART_RATE_MEASURE -> data.toHeartRate() / toHeartRateMeasure()`
  - `FcSyncDataType.OXYGEN / OXYGEN_MEASURE -> data.toOxygen() / toOxygenMeasure()`
- Latest measurement API:
  - `connector.settingsFeature().requestLatestHealthData()`
- Real-time measurement API:
  - `connector.dataFeature().openHealthRealTimeData(FcHealthDataType.HEART_RATE | FcHealthDataType.OXYGEN, 1)`

Implementation direction:

- Add `haylou_fitcloud_sdk` as separate Android/Dart collector entrypoint.
- Prefer a small native helper instead of growing `MainActivity`.
- Keep generic `collectBleMetrics` as fallback.
- Do not read Haylou Fun private DB in production.

## FitCloud SDK Bridge Implementation

Implemented in app code:

- Android Gradle now pulls `com.topstep.wearkit:sdk-base:3.0.2.3` and `com.topstep.wearkit:sdk-fitcloud:3.0.2.3` from TopStep Maven.
- Native helper added: `app/android/app/src/main/kotlin/com/example/watch_guard_flutter/HaylouFitCloudBridge.kt`.
- Main MethodChannel method added: `collectHaylouFitCloudMetrics`.
- Dart entrypoint added: `DeviceScanService.collectHaylouFitCloudMetrics(...)`.
- Connector registry now has `haylou_fitcloud_sdk` with label `Haylou FitCloud SDK`.
- Device lab now recommends `haylou_fitcloud_sdk` for `HAYLOU RT / LS05s`.
- `WatchLayer.refreshSelectedWard()` now routes Haylou/FitCloud/Liesheng/GloryFit/LS05 identities through the SDK collector.
- Haylou SDK samples persist under `sourceAdapterId=haylou_fitcloud_sdk`.
- Generic BLE fallback is still available as `android_ble_metrics`.
- Health Connect fallback is still available as `android_health_layer` when SDK/generic BLE yield no rows.
- `WatchScreen` now has a `Слои подключения` block listing all connector adapters.
- The screen can switch the active watch between `health_layer`, `haylou_fitcloud_sdk`, `vendor_sdk`, `zepp_app_sdk`, and `internal_app`.
- The screen has `Haylou SDK sync` / adapter-specific sync labels for the active device.
- Added `autoCheckWatchLayers`: for saved real devices it activates each device, probes runtime state, pairs if needed, opens BLE session when useful, then runs the correct sync path.
- `runWatchIntegrationCheck` now uses `autoCheckWatchLayers` first, so the visible "check all" action performs real scan/connect/sync before updating diagnostics and upload state.
- Auto-check calls the selected sync path with an internal sync-guard bypass; otherwise the auto-check progress state would block its own `refreshSelectedWard` call.
- If no saved devices exist, auto-check runs a scan and auto-adds only recognizable watch candidates; unknown BLE devices remain manual choices in the scan sheet.

SDK calls wired:

- `FcSDK.Builder(...)`
- `connector.connect(...)`
- `sdk.batteryAbility.requestBattery()`
- `connector.settingsFeature().requestLatestHealthData()`
- `connector.dataFeature().syncData()`
- `FcSyncData` mapping for steps, today total, heart rate, heart-rate measure, oxygen, and oxygen measure.

Verification:

- `/Users/trbrmrdr/Library/Flutter/bin/flutter analyze` -> no issues.
- `./gradlew :app:compileDebugKotlin` from `app/android` -> build successful.
- `./gradlew :app:assembleDebug` from `app/android` -> build successful.
- `./gradlew :app:assembleRelease` from `app/android` -> build successful.
- Release APK installed successfully on Redmi Note 8T `147734e1` over existing app without uninstalling local data.
- App launches on Redmi Note 8T after update; package versionCode is `25` and process starts without a fresh `AndroidRuntime` crash in the latest logcat slice.
- After adding WatchScreen auto-check UI and guard fix: `/Users/trbrmrdr/Library/Flutter/bin/flutter analyze` -> no issues; `./gradlew :app:compileDebugKotlin` -> build successful; `/Users/trbrmrdr/Library/Flutter/bin/flutter test` -> all tests passed.
- Full APK check after the WatchScreen changes: `./gradlew :app:assembleDebug :app:assembleRelease` -> build successful.
- Remaining build output includes existing warnings for deprecated Android BLE APIs and AGP compileSdk 35 support warning; no Haylou/FitCloud compile errors.

Next runtime check:

- Install/run this build on Redmi Note 8T.
- Pair/select `HAYLOU RT / LS05s`.
- Run foreground sync and inspect logs for `Haylou FitCloud SDK result`.
- If SDK returns auth/connect failure, test `bindOrLogin=true` flow or a stored user/device binding before history sync.

## Watch Diagnostics Refactor

Context saved after architecture cleanup:

- `app_controller.dart` had grown because watch integration diagnostics were added there as controller logic.
- The diagnostic DTOs/status enum and pure rules now live in `app/lib/core/models/watch_diagnostics.dart`.
- `AppController.watchIntegrationSummary` is now a thin bridge that builds `WatchDiagnosticsContext` and delegates to `WatchDiagnostics.build(...)`.
- Source matching for `haylou_fitcloud_sdk`, `zepp_app_sdk`, Health Connect, and generic BLE now belongs to the watch diagnostics model instead of the global controller.
- Added `app/test/watch_diagnostics_test.dart` to lock source matching and latest timestamp selection in the watch-domain model.
- Verification after refactor: `/Users/trbrmrdr/Library/Flutter/bin/flutter analyze` -> no issues; `/Users/trbrmrdr/Library/Flutter/bin/flutter test` -> all tests passed.
- Added `app/lib/core/models/watch_device_rules.dart` for shared watch-domain rules: adapter layer labels, sync button labels, fallback freshness text, Haylou/FitCloud identity, Xiaomi companion identity, and scanned-device auto-add heuristics.
- `WatchLayer`, `BackgroundRuntime`, `AppControllerRuntime`, and `WatchScreen` now use `WatchDeviceRules` instead of duplicating those rules locally.
- Split `autoCheckWatchLayers` implementation out of `watch_layer.dart` into `app/lib/core/layers/watch_layer_auto_check.dart` as `_WatchAutoCheckFlow`.
- `watch_layer.dart` remains the facade/runtime owner, while the auto-check orchestration is now isolated for the next flow-by-flow split.
- Verification after shared rules and auto-check split: `/Users/trbrmrdr/Library/Flutter/bin/flutter analyze` -> no issues; `/Users/trbrmrdr/Library/Flutter/bin/flutter test` -> all tests passed.
- Next cleanup target: split the oversized `WatchLayer` into discovery, pairing, sync, Haylou, Zepp, persistence, and auto-check flow files.
