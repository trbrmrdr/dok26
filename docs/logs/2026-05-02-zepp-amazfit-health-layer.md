# Zepp / Amazfit health-layer research

## Continuation handoff

This file is the active context for the Zepp/Amazfit watch-data task. Read it first before changing app/server/admin code.

Current task state:

- Research is done.
- First mobile fix is implemented and verified locally.
- Documentation updates made:
  - this file was created and expanded;
  - `docs/README_START.md` was updated to list this task log under active logs.
- The user explicitly asked to account for admin display before implementation; admin/server contract was inspected and preserved.
- Next meaningful step is live device/admin verification with a freshly installed build on the POCO X6 Pro.

Core conclusion:

```text
The repeated HR symptom is most likely caused by our Health Connect packet/persistence path,
not by Zepp failing completely.

Before the fix, fresh steps could cause a new vital row with an old carried-forward HR value.
That fake HR then appeared in the app graph and admin diagnostics.
```

Immediate next action when resuming:

1. Build/install the updated app on POCO X6 Pro.
2. Open Zepp, force Amazfit sync, then trigger Watch Guard Health Connect sync.
3. Verify local/UI/admin data: steps-only updates must not create fresh HR points.
4. Decide whether direct Zepp App SDK remains blocked or gets real partner/native implementation.

## Goal

Разобраться, почему на Zepp/Amazfit часах в Zepp App пульс меняется, шаги в Watch Guard обновляются, а HR в нашем приложении выглядит одинаковым или устаревшим.

## Device

- phone: `POCO X6 Pro` / `2311DRK48G`
- serial: `V4OFKZOJ6TJVLV69`
- Android: `16`, SDK `36`
- Watch Guard package: `com.example.watch_guard_flutter`
- Watch Guard version on phone: `1.0.1+41`, target SDK `35`
- Zepp package: `com.huami.watch.hmwatchmanager`
- Zepp version on phone: `10.2.5-play`, target SDK `36`
- Health Connect controller: `com.google.android.healthconnect.controller`, Android system provider
- watch visible in Bluetooth: `Amazfit GTR 3 Pro`
- bonded Bluetooth classic address shown by system dump: `D8:80:3C:7B:75:5F`
- connected BLE/GATT channel address shown by system dump: masked as `xx:xx:xx:xx:a4:57`

No raw DB dump was taken from this phone: the app build is release/non-debuggable and `run-as com.example.watch_guard_flutter` is not allowed.

## Documents read

- `docs/README_START.md`
  - confirmed docs/logs workflow and where active task context belongs.
  - confirmed stable conclusions should later move into `app/docs`, `server/docs`, `docs/sdk` or `docs/devices`.
- `docs/sdk/zepp-app-sdk.md`
  - contains the intended Zepp App SDK route and acceptance criteria.
  - describes `sourceAdapterId=zepp_app_sdk`, but does not prove native implementation exists.
- `docs/sdk/xiaomi-mi-fitness.md`
  - confirms Xiaomi/Mi Fitness production route is Health Connect.
  - must not be broken by Zepp fixes.
- `docs/sdk/haylou-fitcloud.md`
  - confirms Haylou has a real FitCloud SDK bridge in app code.
  - Haylou battery-only allowances and SDK route should remain intact.
- `docs/devices/README.md`
  - confirms raw captures stay out of git.
- `app/docs/status.md`
  - confirms current app status: Health Connect bridge exists, Zepp is placeholder/internal, Haylou bridge exists.
- `app/docs/runtime-upload.md`
  - confirms local-first flow, outbox rules, freshness/dedupe by `measuredAtIso`, and no demo data in release.
- `server/docs/admin.md`
  - confirms admin device detail uses the diagnostic window, not old separate health/GPS blocks.
- `server/docs/api-and-storage.md`
  - confirms `health_chunks.samples` contract and source app version/package rules.

## Code areas studied

Mobile app:

- `app/lib/core/services/zepp_app_sdk_service.dart`
  - Dart method channel exists: `watch_guard_flutter/zepp_app_sdk`.
  - Missing native plugin returns `unsupported`.
- `app/lib/core/layers/watch_layer.dart`
  - routes `adapterId == zepp_app_sdk` to `_refreshSelectedWardFromZeppAppSdk`.
  - persists Zepp results as `sourceAdapterId=zepp_app_sdk` if data arrives.
  - has Health Connect and Android collectors paths.
- `app/android/app/src/main/kotlin/com/example/watch_guard_flutter/MainActivity.kt`
  - registers `watch_guard_flutter/device_scan` channel.
  - no `watch_guard_flutter/zepp_app_sdk` native channel registration found.
- `app/android/app/src/main/kotlin/com/example/watch_guard_flutter/HealthConnectBridge.kt`
  - reads `HeartRateRecord`, `OxygenSaturationRecord`, `StepsRecord`.
  - combines HR, SpO2 and steps into one `MetricsPayload`.
  - uses the newest timestamp across all metric types as packet/sample timestamp.
- `app/lib/core/runtime/runtime_data_core.dart`
  - `persistMetricSeries` rolls prior pulse/SpO2/battery through samples.
  - this can copy old HR into a row whose only new real metric is steps.
- `app/lib/core/services/local_database_backend_io.dart`
  - dedupe checks only latest `measured_at_iso` per ward/device/source adapter.
  - if old HR is assigned a newer steps timestamp, it is treated as a fresh vital.
- `app/lib/core/services/upload_service.dart`
  - builds health upload items from both pending vitals and pending metrics.
  - vitals become `{t, hr/spo2/battery, source, pkg}` samples.
  - `DeviceMetricRecord(metricKey=steps)` becomes `{t, steps, source, pkg}` sample.

Server/admin:

- `server/runtime/sources/services/health-chunks.service.ts`
  - normalizes `hr`, `spo2`, `steps`, `battery`.
  - computes `latestHeartRate`, counts, and stores compact samples.
- `server/runtime/sources/routes/admin-api/devices.ts`
  - `GET /admin-api/devices/:deviceId/diagnostic-window`.
  - expands `health_chunks.samples` into `healthSamples`.
  - returns `heart_rate`, `spo2`, `steps`, `battery`, source and device/app metadata.
- `server/runtime/sources/routes/admin-api/charts.ts`
  - returns health chart points from `health_chunks.samples`.
- `server/admin_panel/src/components/DeviceDetail.tsx`
  - custom device page with data scope, summary, phone config and diagnostic window.
- `server/admin_panel/src/components/DeviceDiagnosticsTool.tsx`
  - table/timeline/inspector for health samples, GPS, runtime logs and snapshots.
- `server/admin_panel/src/components/DeviceTrackMap.tsx`
  - draws health badges/labels on map.
  - labels a point as HR if `heart_rate` exists, otherwise SpO2, otherwise steps.
- `server/admin_panel/src/resources.ts`
  - `Health Chunks` generic resource still exposes raw `health_chunks`.
- `server/schema.watch_guard_mvp.sql`
  - `health_chunks.samples` and `summary` are the source for diagnostics/latest summary.

## Current facts

- Zepp App is installed, running, and has foreground/service processes.
- Zepp holds a Bluetooth/GATT client connection through `com.huami.watch.hmwatchmanager`.
- Zepp has Health Connect write permissions for heart rate, oxygen saturation, steps, sleep, calories and other health types.
- Watch Guard has Health Connect read permissions for heart rate, oxygen saturation and steps.
- Watch Guard does not have `android.permission.health.READ_HEALTH_DATA_IN_BACKGROUND` on this Android 16 phone.
- Android activity dump still contains older crashes of `RuntimeForegroundService` around foreground-service location eligibility on target SDK 35. A current `RuntimeForegroundService` is running, but this remains a background reliability risk.
- Current UI screenshot shows the Watch tab. "Active device" says BLE watch is not selected, so current flow can work through system Health Connect but is not tied to the Amazfit device card.
- Current debug console shows many runtime logs queued locally: `29513 sent`, `2096 pending`, `31609 total`.

## Live phone commands already run

These were used to establish the current POCO/Zepp facts:

```text
adb devices -l
adb shell getprop ro.product.model
adb shell getprop ro.build.version.release
adb shell getprop ro.build.version.sdk
adb shell pm list packages | grep -i -E 'zepp|huami|amazfit|health|fitness|wear|watch|xiaomi|mi|haylou'
adb shell dumpsys package com.example.watch_guard_flutter
adb shell dumpsys package com.huami.watch.hmwatchmanager
adb shell dumpsys activity processes | grep -i -E 'watch_guard|zepp|huami|amazfit|healthconnect|healthdata|fitness|wearable'
adb shell dumpsys bluetooth_manager | grep -i -E 'Amazfit|Zepp|Huami|GTR|Gatt|Client|Connected|bond|BLE|watch'
adb shell run-as com.example.watch_guard_flutter ...
adb shell logcat -d -t 1000 | grep -i -E 'WG_HC|WatchGuard|watch_guard|Zepp|huami|Health Connect|pulse|heart|steps'
adb exec-out screencap -p
adb shell uiautomator dump
```

Important command result:

```text
run-as: package not debuggable: com.example.watch_guard_flutter
```

So local app SQLite cannot be pulled from this release APK without a debug build, root, or app-side export.

## Code findings

- Flutter has a `ZeppAppSdkService` with method channel `watch_guard_flutter/zepp_app_sdk`.
- `WatchLayer.refreshSelectedWard` routes devices with `adapterId == zepp_app_sdk` into `_refreshSelectedWardFromZeppAppSdk`.
- `_refreshSelectedWardFromZeppAppSdk` persists rows as `sourceAdapterId=zepp_app_sdk` if the service returns data.
- Android `MainActivity.configureFlutterEngine` registers only the device scan/runtime channel `watch_guard_flutter/device_scan`.
- No Android native handler for `watch_guard_flutter/zepp_app_sdk` exists in the repo right now.
- Therefore the current app cannot actually read Zepp App SDK data. The Dart service will return `unsupported` with "Zepp App SDK native bridge ещё не подключён для этой сборки."
- Health Connect bridge currently combines HR, SpO2 and steps into one payload and uses the newest timestamp across all metrics as the sample timestamp.
- `RuntimeDataCore.persistMetricSeries` rolls previous `pulse`/`spo2` forward into later samples. If a sample contains only fresh steps, the old pulse can be written again with the steps timestamp.
- Local dedupe only checks `measured_at_iso` per ward/device/source adapter. If old HR is copied onto a newer steps timestamp, dedupe treats it as a new vital row.
- Upload already builds health chunks from two local sources:
  - `DeviceVitalRecord` -> sample with `hr`/`spo2`/`battery`;
  - `DeviceMetricRecord` with `metricKey=steps` -> sample with `steps`.
  Therefore the correct mobile fix is to prevent steps-only data from creating fake vital rows, not to remove steps from upload.

## Admin findings

- Admin device detail is a custom screen, not just generic CRUD.
- Main entry: `server/admin_panel/src/components/DeviceDetail.tsx`.
- Diagnostic display lives in `server/admin_panel/src/components/DeviceDiagnosticsTool.tsx`.
- The diagnostic window loads `GET /admin-api/devices/:deviceId/diagnostic-window`.
- Server endpoint expands `health_chunks.samples` into `healthSamples`.
- Each health sample row currently exposes:
  - `timestamp`
  - `heart_rate`
  - `spo2`
  - `steps`
  - `battery`
  - `source`
  - `source_device_id`
  - `source_app_version`
  - `source_package_name`
  - `source_device_label`
  - raw `sample`
- Diagnostic UI displays health samples in:
  - chips/counts;
  - unified timeline;
  - health samples table;
  - map overlay via `DeviceTrackMap`;
  - inspector nearest-health block and raw JSON.
- `DeviceTrackMap` labels a health point as HR if `heart_rate` exists, otherwise SpO2, otherwise steps. If mobile creates fake HR on steps-only updates, admin map/timeline will also show false HR badges.
- Generic `Health Chunks` resource still shows raw `health_chunks.samples` and `summary`; it will reflect whatever the mobile upload sends.
- `device_diagnostics_latest.latest_health_summary` comes from server-side `health_chunks.summary`, where counts are derived from sample keys. It will become more accurate once fake HR samples stop being uploaded.

## Admin impact

Mobile/server changes must preserve the admin contract:

- `health_chunks.samples` still contains compact samples with `t`, `hr`, `spo2`, `steps`, `battery`, `source`, `pkg`.
- Steps-only samples must remain visible in admin as steps rows, but with `heart_rate = null`.
- HR samples must keep the real HR measurement timestamp.
- Source fields should be clear enough for admin to distinguish Zepp/Health Connect/phone sources.
- Do not break `diagnostic-window`, `charts/devices/:deviceId/health`, `Health Chunks`, map overlay, timeline selection or inspector.

## Data model decision for the fix

Keep the existing server contract:

```json
{
  "samples": [
    { "t": "2026-05-02T20:00:00.000Z", "hr": 72, "source": "Zepp", "pkg": "com.huami.watch.hmwatchmanager" },
    { "t": "2026-05-02T20:01:00.000Z", "steps": 8024, "source": "Zepp", "pkg": "com.huami.watch.hmwatchmanager" }
  ]
}
```

Do not upload a steps-only sample like this:

```json
{ "t": "2026-05-02T20:01:00.000Z", "hr": 72, "steps": 8024 }
```

unless the source really measured HR at the same timestamp. A row containing both HR and steps is valid only when those values came from the same real sample or the source explicitly represents them as one measurement.

Preferred local model:

- HR/SpO2/battery -> `DeviceVitalRecord` only when the incoming sample has real vital data.
- steps -> `DeviceMetricRecord(metricKey=steps)`.
- upload may still combine pending vital and metric records into one `health_chunks` batch, but as separate samples with their own timestamps.

## Implementation completed on 2026-05-02

Changed mobile behavior:

- `app/android/app/src/main/kotlin/com/example/watch_guard_flutter/HealthConnectBridge.kt`
  - Health Connect now emits separate sample objects for HR, SpO2 and steps.
  - HR sample uses the HR sample timestamp.
  - SpO2 sample uses the SpO2 record timestamp.
  - steps sample uses the latest steps record end timestamp when available.
  - top-level `sampledAtIso` still represents the freshest metric in the packet for sync status, but it is no longer used to fake a vital timestamp inside steps-only samples.
- `app/lib/core/runtime/runtime_data_core.dart`
  - `persistMetricSeries` now writes vital rows only from samples with real vital payload: HR, SpO2 or explicit battery-only payload when that mode is enabled.
  - steps-only samples do not create `DeviceVitalRecord` rows.
  - previous `initialPulse`/`initialSpo2` values are no longer carried into sample rows.
  - vital samples with the same timestamp/source are merged before local dedupe, so an HR sample and SpO2 sample at the same instant become one row instead of losing the second metric.
  - Haylou/FitCloud battery-only behavior stays behind the existing explicit `allowBatteryOnly*` flags.
- `app/lib/core/runtime/runtime_data_core.dart`
  - `persistSupplementalMetrics` now persists steps from individual samples first, preserving sample timestamp/source metadata.
  - fallback to top-level `result.steps` remains for older/simple collectors.
- `app/lib/core/services/upload_service.dart`
  - added `UploadService.healthSamplesForTesting` so tests can assert the compact `health_chunks.samples` shape.
  - upload behavior remains compatible with admin/server: vitals and steps can be uploaded in one health chunk, but as separate compact samples.

Tests added:

- `app/test/runtime_data_core_test.dart`
  - steps-only Health Connect samples do not create carried-forward pulse rows.
  - HR samples persist with their own measurement timestamp even when a fresher steps sample exists.
  - HR and SpO2 samples at the same timestamp/source are merged before local dedupe.
- `app/test/local_database_backend_test.dart`
  - health upload samples keep vitals and steps separate: `{t, hr}` and `{t, steps}`, not fake mixed rows.

Admin impact after implementation:

- No server schema change was needed.
- No admin UI code change was needed for this first fix because `diagnostic-window` already maps missing `hr` to `heart_rate=null`.
- Existing admin map/timeline/table behavior becomes more accurate once mobile stops uploading fake HR samples.
- A possible later admin improvement is a metric-kind/source filter or explicit `HR / SpO2 / steps / battery / mixed` label, but it is not required to fix the false HR symptom.

Verification completed:

```text
cd app
/Users/trbrmrdr/Library/Flutter/bin/dart format test/runtime_data_core_test.dart test/local_database_backend_test.dart lib/core/runtime/runtime_data_core.dart lib/core/services/upload_service.dart
/Users/trbrmrdr/Library/Flutter/bin/flutter analyze
/Users/trbrmrdr/Library/Flutter/bin/flutter test test/runtime_data_core_test.dart test/local_database_backend_test.dart
/Users/trbrmrdr/Library/Flutter/bin/flutter test
```

Results:

- `dart format`: 4 files checked, 0 changed.
- `flutter analyze`: no issues found.
- focused Flutter tests: 12 tests passed.
- full Flutter tests: 25 tests passed.

Android native verification:

```text
cd app/android
./gradlew compileDebugKotlin
```

Result:

- Kotlin debug compile succeeded.
- Remaining output only includes existing project-level Gradle warnings about Android Gradle Plugin / compileSdk / Gradle deprecations.

Server/admin verification:

```text
cd server/runtime
npm run type-check

cd server/admin_panel
npm run type-check
```

Result:

- server runtime type-check passed.
- admin panel type-check passed.

## Likely cause of "steps change, HR stays the same"

The most likely bug is not Zepp itself. It is our mixed Health Connect persistence:

```text
Zepp App writes steps more often/fresher than HR
Health Connect bridge returns one combined packet
packet timestamp becomes fresh steps timestamp
RuntimeDataCore carries previous HR into that packet
new vital row is inserted with old HR and fresh timestamp
UI graph/history sees repeated pulse values
```

This explains the observed behavior: steps look realistic and move, while HR/history can repeat even when the watch UI has different heart-rate values.

## What exists now by watch type

- Xiaomi / Redmi / Mi Fitness:
  - verified production route exists: watch -> Mi Fitness -> Health Connect -> Watch Guard -> local outbox -> server;
  - verified pulse from Mi Fitness was read and uploaded on Redmi Note 8T;
  - stable notes live in `docs/sdk/xiaomi-mi-fitness.md` and `docs/logs/2026-05-02-xiaomi-health-layer.md`.
- Haylou / FitCloud:
  - real Android FitCloud bridge exists in code;
  - route is documented in `docs/sdk/haylou-fitcloud.md`;
  - still needs real runtime verification with HAYLOU RT / LS05s.
- Zepp / Amazfit:
  - UI/device-lab profile, adapter id and Dart service exist;
  - Zepp App and Amazfit watch are present on the POCO phone;
  - Zepp App can write to Health Connect;
  - direct Zepp SDK native bridge is not implemented in this repo yet;
  - production data path today is effectively Health Connect fallback, not `zepp_app_sdk`.

## Do not break

- Do not break verified Xiaomi/Mi Fitness Health Connect route.
- Do not weaken Health Connect read permission flow; it is the current working fallback for Xiaomi and Zepp.
- Do not read private Zepp/companion DBs in production.
- Do not store stale watch measurements as fresh graph points.
- Keep source attribution separate:
  - `android_health_layer` / `android_health_background` for Health Connect;
  - `zepp_app_sdk` only for real Zepp SDK bridge data;
  - `haylou_fitcloud_sdk` only for FitCloud SDK data.
- Do not change server DB schema unless a concrete admin/server need appears. Current `health_chunks.samples` contract can represent the fix.
- Do not backfill/delete old rows automatically. Existing fake/repeated HR rows can remain historical unless a separate migration is explicitly accepted.
- Do not remove steps upload from `health_chunks`; admin needs steps samples for diagnostics.

## Plan

1. Add/adjust tests before changing behavior.
   - Mobile unit test: previous HR exists, new Health Connect packet has only steps -> no new vital row, one metric row.
   - Mobile unit test: new HR packet -> vital row uses HR timestamp.
   - Upload test or focused existing test: pending vital and pending steps become separate health samples in one chunk if both are pending.
   - Admin/server test where feasible: `diagnostic-window` maps a steps-only sample to `heart_rate=null`, `steps=value`.
2. Split Health Connect metrics by measurement type before persistence.
   - HR vital rows must use HR sample time only.
   - SpO2 vital rows must use SpO2 sample time only.
   - Steps must go only to `metric_samples` with steps time/window.
   - Do not create a new vital row from a steps-only packet.
3. Tighten `RuntimeDataCore.persistMetricSeries`.
   - Do not roll previous pulse into a row unless that row is explicitly a vital sample.
   - For samples with only steps/calories, persist only supplemental metrics.
   - Keep Haylou/FitCloud battery-only allowances intact where explicitly enabled.
4. Preserve upload/admin contract.
   - Keep `DeviceMetricRecord(metricKey=steps)` uploadable as health sample `{t, steps, source, pkg}`.
   - Keep `DeviceVitalRecord` uploadable as health sample `{t, hr/spo2/battery, source, pkg}`.
   - Do not set `hr` on a steps-only upload sample.
   - Ensure `sourceAdapterId` stays `android_health_layer` / `android_health_background` for Health Connect fallback, not `zepp_app_sdk`.
5. Update admin diagnostics if the current display is not explicit enough after the mobile fix.
   - In health samples table, add/verify source package and app/source adapter visibility.
   - Consider a derived metric-kind label (`HR`, `SpO2`, `steps`, `battery`, `mixed`) so steps-only rows are visually separate from HR points.
   - In map labels, keep HR labels only for real `heart_rate`; steps-only health points should be labelled as steps and not counted as HR evidence.
   - In inspector, show nearest health with metric-kind/source so stale HR vs fresh steps is obvious.
6. Add source diagnostics for Health Connect on the Watch screen.
   - Show source package/label per metric when possible.
   - Make it visible when steps source is phone/Android but HR source is Zepp or missing.
7. Validate on the POCO phone.
   - Open Zepp, force watch sync.
   - Trigger Health sync in Watch Guard.
   - Confirm whether Health Connect returns Zepp HR rows and their real timestamps.
   - Confirm graph does not repeat old HR after a steps-only update.
8. Validate in admin.
   - Open device detail with `linked` scope.
   - Use diagnostic window around the Zepp sync time.
   - Confirm health samples table shows steps-only rows without HR.
   - Confirm map/timeline/inspector no longer imply a fresh HR event when only steps updated.
   - Confirm `Health Chunks` raw samples and `latest_health_summary` counts match the new sample split.
9. Decide Zepp direct SDK route.
   - If official Zepp App SDK / partner API artifacts and credentials are available, implement Android native channel for `watch_guard_flutter/zepp_app_sdk`.
   - If no official local SDK is available, mark direct Zepp SDK as blocked and keep Health Connect as the production Zepp route.
10. Background reliability.
   - Fix target-35 foreground service start rules so health/runtime does not crash when started from an ineligible background state.
   - Request or guide the user to grant Health Connect background read if Android 16 allows it.

## Implementation details to check while coding

- Search first:
  - `RuntimeDataCore.persistMetricSeries`
  - `_persistAndroidSystemHealthMetrics`
  - `_persistSystemMetrics`
  - `_persistZeppAppSdkMetrics`
  - `_persistHaylouFitCloudSdkMetrics`
  - `persistSupplementalMetrics`
  - `_buildHealthItems`
- Be careful with Haylou:
  - `allowBatteryOnlySampleRows`
  - `allowBatteryOnlySingleRow`
  - `_vitalOnlyMetricsResult`
  - `_persistHaylouFitCloudSteps`
- Health Connect result shape may need richer native output:
  - current bridge has one `sampledAtIso`;
  - a better shape is separate samples or separate timestamps for HR/SpO2/steps.
- Server currently accepts compact samples without schema change.
- Admin chart endpoint and diagnostic endpoint both read sample fields from JSON; if sample split is correct, admin should mostly fix itself.

## Suggested code change order

1. Add a failing mobile test around `RuntimeDataCore.persistMetricSeries` or the nearest storage-level path.
2. Adjust `persistMetricSeries` so it only writes vital rows for samples with real vital/battery payload, respecting explicit battery-only options.
3. Ensure `persistSupplementalMetrics` persists steps from samples, not only `result.steps`, if native Health Connect starts returning multiple samples.
4. Adjust `HealthConnectBridge.collectMetrics` if needed so HR, SpO2 and steps can be represented as distinct sample objects with distinct timestamps.
5. Add/adjust upload tests for mixed pending health items.
6. Add admin/server test or manual admin verification for steps-only rows.
7. Run mobile tests/analyze.
8. Run server/admin tests/build if available.
9. Install on POCO and verify with Zepp sync.
10. Open admin diagnostic window and verify health samples/map/timeline/inspector.

## Remaining work after first implementation

Still required before calling the Zepp/Amazfit route complete:

- Install this updated build on the POCO X6 Pro and reproduce with live Zepp sync.
- Confirm Health Connect returns Zepp HR rows after Zepp finishes downloading from the Amazfit GTR 3 Pro.
- Confirm a steps-only update changes steps in Watch Guard/admin without adding a fresh HR point.
- Confirm an actual HR update creates a new HR point with the HR measurement timestamp.
- Check the admin device detail page with `linked` scope and a narrow time window around the sync.
- Decide whether to add admin metric-kind/source filters after seeing real diagnostic data.
- Decide direct Zepp SDK status:
  - if official Zepp SDK / partner access is available, implement native Android channel for `watch_guard_flutter/zepp_app_sdk`;
  - otherwise document `zepp_app_sdk` as blocked/placeholder and keep Health Connect as the supported Zepp production route.
- Separately address Android target-35 foreground service reliability and Health Connect background-read permission, because they affect background sync freshness.

## 2026-05-05 study: honest Zepp foreground fallback

User request:

```text
Для Zepp сделать честный foreground fallback:
если native SDK unsupported, запускать Health Connect route и явно писать android_health_layer, не zepp_app_sdk.
```

Current code facts without a connected phone:

- `ZeppAppSdkService` is still only a Dart platform-channel wrapper.
- Android native handler for `watch_guard_flutter/zepp_app_sdk` is still not present.
- `ZeppAppSdkService.collectLatest` returns `DeviceMetricsStatus.unsupported` on `MissingPluginException`.
- `WatchLayer.refreshSelectedWard` routes active `adapterId=zepp_app_sdk` devices into `_refreshSelectedWardFromZeppAppSdk`.
- `_refreshSelectedWardFromZeppAppSdk` currently:
  - calls Zepp SDK service;
  - persists only via `_persistZeppAppSdkMetrics`;
  - writes `sourceAdapterId=zepp_app_sdk` in device state even when the SDK produced no rows;
  - does not call Health Connect fallback.
- The existing Health Connect foreground route already persists with `sourceAdapterId=android_health_layer`.
- `docs/sdk/README.md` says source ids must reflect the actual source:
  - Zepp SDK -> `zepp_app_sdk`;
  - Health Connect foreground -> `android_health_layer`;
  - Health Connect background -> `android_health_background`.
- `docs/sdk/README.md` also says Zepp Health Connect route must remain Zepp/Amazfit source, not Haylou/Xiaomi.
- `WatchDiagnostics.sourceMatchesAdapter('android_health_layer', 'zepp_app_sdk')` is currently false. This is correct for source separation, but it means Zepp fallback data will not be shown as Zepp SDK data unless diagnostics explicitly understands "Zepp device using Health Connect fallback".

Important observed product fact from the user:

- In the Zepp companion app itself, the watch has a full heart-rate graph/history.
- In Watch Guard, the user currently sees at most steps, but not heart rate.
- Therefore the watch is measuring HR and Zepp App has received HR history from the watch.
- The remaining gap is after Zepp App:
  - Zepp App may not be writing HR history to Health Connect, even though it shows HR internally;
  - Zepp App may write steps to Health Connect but not HR because of Zepp settings/permissions/export policy;
  - Watch Guard may be reading a Health Connect window/source where only steps are present;
  - Watch Guard currently has no real native Zepp SDK route, so it cannot read Zepp's internal HR graph directly.
- This means the fallback is useful but may still only produce steps until we verify Health Connect contains Zepp HR rows.
- If Health Connect contains no Zepp HR rows while Zepp App UI has HR history, a real Zepp SDK/partner/API route is required for HR history, or we must document the Health Connect limitation clearly in UI/admin.

Design decision for the next implementation:

- Do not pretend that Health Connect fallback is Zepp SDK.
- If native Zepp SDK is unsupported, run Health Connect foreground collector.
- Persist fallback rows with:
  - `sourceAdapterId=android_health_layer`;
  - `deviceId=currentBinding.deviceId` for an active Zepp watch fallback, so the row is tied to the selected watch card;
  - Health Connect `sourcePackageName/sourceLabel` preserved from the actual Zepp/Amazfit writer.
- Persist fallback device state with:
  - `sourceAdapterId=android_health_layer`;
  - sync state like `zepp_health_fallback_saved`, `zepp_health_fallback_empty`, `zepp_health_fallback_rejected`, or `zepp_health_fallback_failed`;
  - status text that explicitly says SDK is unsupported and Health Connect fallback was used.
- Keep `zepp_app_sdk` rows/states only for real native SDK samples.

Source filter required before saving fallback:

- Add a Zepp/Amazfit source rule near `WatchDeviceRules.isHaylouFitCloudHealthSource`.
- Accept Health Connect rows only if package/label/sample sources look like Zepp/Amazfit/Huami, for example:
  - `com.huami.watch.hmwatchmanager`;
  - source label contains `Zepp`;
  - source label contains `Amazfit`;
  - source identity contains `Huami`.
- Reject Xiaomi/Mi Fitness and Haylou/FitCloud rows under an active Zepp device.
- Log rejected source package/label in runtime log and device state.

Implementation plan:

1. Add tests first.
   - `WatchDeviceRules.isZeppHealthSource` accepts `com.huami.watch.hmwatchmanager`, `Zepp`, `Amazfit`, `Huami`.
   - It rejects `com.xiaomi.wearable` / `Mi Fitness`.
   - It rejects `com.yingsheng.hayloufun` / `Haylou Fun`.
   - Zepp fallback source matching remains honest: persisted rows are `android_health_layer`, not `zepp_app_sdk`.
2. Add Zepp source helper in `WatchDeviceRules`.
   - Mirror the Haylou source helper shape.
   - Support top-level source package/label and per-sample source package/label.
3. Refactor `_refreshSelectedWardFromZeppAppSdk`.
   - Run SDK first.
   - If SDK returns saved rows, keep current `zepp_app_sdk` behavior.
   - If SDK status is `unsupported`, and Health Connect is enabled/available, run foreground Health Connect fallback.
   - If SDK returns failed/empty for a reason other than unsupported, do not silently hide that behind fallback unless we decide this explicitly later.
4. Add a Zepp Health Connect fallback persistence path.
   - Use `_persistAndroidSystemHealthMetrics(currentBinding, healthResult)` or equivalent.
   - Ensure row source adapter remains `android_health_layer`.
   - Ensure row device id stays `currentBinding.deviceId`, not the generic `android-health-connect` virtual device id.
5. Add Zepp fallback message/state helpers.
   - Message must say "Zepp SDK unsupported; Health Connect fallback used".
   - State must make admin/debug logs searchable: `zepp_health_fallback_*`.
6. Adjust watch diagnostics.
   - Do not make `sourceMatchesAdapter('android_health_layer', 'zepp_app_sdk')` globally true.
   - Instead, Zepp-specific checks should look for explicit fallback device state or Health Connect rows from Zepp/Amazfit source.
   - UI should show fallback as `Health Connect fallback`, not `SDK ответил`.
7. Update stable docs after code is verified.
   - `docs/sdk/zepp-app-sdk.md`: document direct SDK vs Health Connect fallback source ids.
   - `app/docs/status.md`: say Zepp direct SDK is still unsupported, but honest foreground Health Connect fallback exists.
   - This task log remains the implementation history.
8. Verification without phone.
   - `flutter test test/watch_diagnostics_test.dart`
   - `flutter test test/runtime_data_core_test.dart test/local_database_backend_test.dart`
   - `flutter analyze`
9. Verification with phone later.
   - Install updated build on POCO X6 Pro.
   - Open Zepp and force watch sync.
   - Trigger Watch Guard Zepp sync.
   - Confirm logs show SDK unsupported -> Health Connect fallback.
   - Confirm local rows/chunks use `android_health_layer`.
   - Confirm `sourcePackageName` is Zepp/Amazfit/Huami.
   - Compare Zepp App HR graph against Health Connect reads:
     - if Watch Guard still sees only steps, check whether Health Connect has any `HeartRateRecord` from `com.huami.watch.hmwatchmanager`;
     - if Health Connect has Zepp HR rows but Watch Guard does not save them, fix our Health Connect read/filter/window;
     - if Health Connect has only Zepp steps and no Zepp HR, mark Health Connect fallback as steps-only for this Zepp setup and move HR-history work to real Zepp SDK/partner route.
   - Confirm no fallback row is saved from Xiaomi/Haylou sources under the Zepp watch.
   - Confirm admin diagnostic window shows fallback source honestly.

Acceptance for this subtask:

- Active Zepp device no longer dead-ends when native SDK is unsupported.
- Foreground Health Connect fallback runs automatically only for SDK `unsupported`.
- Saved health rows from fallback have `sourceAdapterId=android_health_layer`.
- No fallback row is saved as `zepp_app_sdk`.
- Fallback saves only Zepp/Amazfit/Huami Health Connect sources.
- If Zepp App shows HR history but Health Connect fallback returns only steps, the app/admin/debug UI must say that Health Connect has no Zepp HR rows instead of implying the watch has no HR.
- Final Zepp HR-history support is not accepted as complete until one of these is true:
  - Health Connect is verified to expose Zepp HR and Watch Guard saves it correctly;
  - or a real native/partner Zepp SDK route reads HR history directly and stores it as `zepp_app_sdk`.
- Watch screen/debug/admin wording distinguishes "Zepp SDK" from "Health Connect fallback".
- Xiaomi and Haylou routes keep their current source separation behavior.

## 2026-05-05 clarification: multi-layer collection, not fallback-only

User clarified the intended architecture:

```text
Мы всегда спрашиваем Health Connect.
Скорее там данных не будет, но мы всё равно спрашиваем.
И мы всегда спрашиваем остальные слои, чтобы добиться всех данных.
На сервер отправляем данные всего, что получили, с нужным id.
```

Additional correction from the user:

```text
generic BLE не нужен.
BLE - это Bluetooth; SDK для Bluetooth у этих часов фактически нет.
Эта ветка не работает повсюду и не должна быть планом health data collection.
Health Connect спрашиваем всегда по всем типам часов, не только Zepp.
```

This supersedes the earlier "SDK unsupported -> Health Connect fallback" framing. The correct model is not "one winning route". The correct model is a collection session that probes Health Connect plus real vendor/app SDK/API layers and persists each real sample with honest attribution. Generic BLE/GATT is excluded from the production health plan.

Current code gap:

- `WatchLayer.refreshSelectedWard` still chooses one route early:
  - Haylou route;
  - Zepp route;
  - Android collectors route;
  - unsupported adapter message.
- `_refreshSelectedWardFromZeppAppSdk` currently asks only Zepp SDK and stops.
- `_refreshSelectedWardFromHaylouFitCloudSdk` and background Haylou currently run Health Connect only after older SDK/legacy branches fail; this must change so Health Connect is always queried.
- Generic Android collectors currently ask Health Connect and BLE in one session, but BLE should not be treated as a production health layer.
- Background runtime has the same fallback-shaped behavior for Haylou and no Zepp-specific multi-layer session.
- Upload path can already carry mixed health sources:
  - each compact sample includes `sourceAdapterId`;
  - top-level health chunk source becomes `mixed_health` if records have different source adapters;
  - server stores `summary.sourceAdapterIds` from sample-level source ids.
- Therefore the missing part is mainly mobile collection orchestration and device/source routing, not server schema.

Global watch collection rule:

- For every watch family, always ask Health Connect when enabled/available:
  - Xiaomi/Mi Fitness;
  - Zepp/Amazfit;
  - Haylou/FitCloud;
  - future companion-app routes.
- Also ask the real vendor/app SDK/API layer for that watch family when it exists or is under investigation.
- Do not ask generic BLE as a health-data route.
- Do not let one successful layer hide another successful layer.
- Persist every real sample with the actual source adapter id and source package/label.

New Zepp design:

- A foreground Zepp sync should run a `ZeppMultiLayerSync`, not a single SDK call.
- For an active Zepp/Amazfit watch, the session should ask:
  - L1 Health Connect foreground (`android_health_layer`) every time if enabled/available;
  - L2 Zepp App SDK (`zepp_app_sdk`) every time, even if currently unsupported, so debug state records the gap;
  - later: any official Zepp cloud/partner/API route if we add it.
- Each layer result is persisted independently:
  - Health Connect rows -> `sourceAdapterId=android_health_layer`;
  - real Zepp SDK rows -> `sourceAdapterId=zepp_app_sdk`;
  - background Health Connect rows -> `sourceAdapterId=android_health_background`.
- We should not skip Health Connect just because SDK produced data.
- We should not skip SDK just because Health Connect produced data.
- We should not mark Health Connect data as Zepp SDK data.

Device/source id routing:

- Active Zepp sync may attach accepted Zepp/Amazfit Health Connect rows to `currentBinding.deviceId`.
- But if Health Connect returns another companion source, do not attach it to the Zepp watch:
  - Xiaomi/Mi Fitness source should go to Xiaomi mapped device or the system health virtual device until a mapping exists;
  - Haylou/FitCloud source should go to Haylou mapped device or the system health virtual device until a mapping exists;
  - unknown source should stay system-level / diagnostic, not be stored as Zepp.
- For this task's first implementation, keep Zepp active sync conservative:
  - persist only Zepp/Amazfit/Huami Health Connect rows under the Zepp binding;
  - reject non-Zepp Health Connect rows for the Zepp binding with a clear runtime log;
  - separately keep the global/system Health Connect collector available so no source is lost at the ecosystem level.
- Longer-term, add a source-to-device resolver:
  - `com.huami.watch.hmwatchmanager` / Zepp / Amazfit / Huami -> Zepp/Amazfit binding;
  - `com.xiaomi.wearable` / Mi Fitness -> Xiaomi/Mi Fitness binding;
  - `com.yingsheng.hayloufun` / Haylou/FitCloud -> Haylou binding;
  - unknown/system Android -> `android-health-connect` virtual device.

What "all data" means for these watches:

- HR latest and history:
  - first check Health Connect HR rows every session;
  - if Zepp App has HR graph but Health Connect has no Zepp HR rows, Health Connect cannot be the complete HR route for this setup;
  - then required route is real Zepp SDK/partner/cloud/API or another official export path.
- SpO2:
  - same as HR: ask Health Connect and Zepp SDK/API; keep timestamps separate.
- Steps:
  - Health Connect likely has steps first; persist steps as metric rows, not fake HR.
- Battery:
  - likely not in Health Connect; ask real SDK/API when possible, not generic BLE.
- Sleep/workouts/calories:
  - not fully wired in current local model/upload yet;
  - plan separately after HR/SpO2/steps/battery are reliable.

Revised implementation plan:

1. Add tests for source routing.
   - Zepp Health Connect source accepted for Zepp binding.
   - Xiaomi/Haylou Health Connect source rejected for Zepp binding.
   - `android_health_layer` remains honest and is not treated as `zepp_app_sdk`.
2. Introduce `WatchDeviceRules.isZeppHealthSource`.
   - Accept Zepp/Amazfit/Huami package/label/sample sources.
   - Reject Xiaomi/Haylou sources.
3. Change all watch foreground syncs to ask Health Connect every time.
   - Zepp/Amazfit: Health Connect + Zepp SDK/API layer.
   - Xiaomi/Mi Fitness: Health Connect + future Xiaomi SDK/API layer.
   - Haylou/FitCloud: Health Connect + FitCloud SDK layer.
   - Do not add generic BLE to these routes.
4. Replace `_refreshSelectedWardFromZeppAppSdk` with a Zepp multi-layer foreground sync.
   - Always call Health Connect when enabled/available.
   - Always call Zepp SDK service and record unsupported/error/empty/saved status.
5. Persist each layer separately.
   - Use `_persistAndroidSystemHealthMetrics` for accepted Health Connect Zepp rows.
   - Use `_persistZeppAppSdkMetrics` only for actual Zepp SDK rows.
   - Keep separate row counts: `healthRowCount`, `sdkRowCount`.
6. Remove/disable generic BLE from production health flows.
   - Keep Bluetooth only for discovery/pairing/diagnostics where needed.
   - `android_ble_metrics` should not be used in new watch health plans.
7. Add Zepp sync state/message helpers.
   - Examples:
     - `zepp_multilayer_saved`
     - `zepp_health_saved_sdk_unsupported`
     - `zepp_sdk_saved_health_empty`
     - `zepp_multilayer_empty`
     - `zepp_multilayer_rejected`
   - Message should name what happened per layer: `L1 Health Connect`, `L2 Zepp SDK/API`.
8. Update watch diagnostics.
   - Zepp check should show all layer states, not one bridge status.
   - If Health Connect has steps only, show: `Health Connect: steps only, no Zepp HR rows`.
   - If Zepp SDK unsupported, show it as a missing direct SDK route, not as watch failure.
9. Keep upload/server contract.
   - Do not add DB schema for this step.
   - Let upload send mixed health chunks when needed.
   - Ensure each sample includes `sourceAdapterId`, `source/pkg`, and correct measured time.
   - Verify server summary keeps `sourceAdapterIds`.
10. Add stable docs after implementation.
   - `docs/sdk/zepp-app-sdk.md`: direct SDK is desired for HR history; Health Connect is always asked but may be partial.
   - `app/docs/runtime-upload.md`: multi-layer health collection can produce mixed health chunks with sample-level source ids.
   - `app/docs/status.md`: current Zepp status after implementation.
11. Verification without phone.
   - `flutter test test/watch_diagnostics_test.dart`
   - `flutter test test/runtime_data_core_test.dart test/local_database_backend_test.dart`
   - `flutter analyze`
12. Verification with phone.
   - Force Zepp App sync.
   - Run Watch Guard Zepp multi-layer sync.
   - Confirm logs show all attempted layers.
   - Confirm Health Connect result tells whether Zepp HR exists or only steps exist.
   - Confirm any real HR row is stored with the actual measurement timestamp and source id.
   - Confirm no Xiaomi/Haylou Health Connect row is stored under the Zepp watch id.
   - Confirm upload/admin show sample-level source ids and source package.

Acceptance for Zepp/Amazfit route after this plan:

- A Zepp sync always attempts Health Connect and Zepp-specific/direct layers.
- Xiaomi and Haylou syncs also always attempt Health Connect when available, plus their real SDK/API layer.
- Generic BLE is not part of the production health data route.
- All successful layer outputs are persisted; no successful layer hides another layer.
- Rows use the actual source adapter id, not the selected UI adapter id.
- Server receives every persisted row with the correct server device id and sample-level source id.
- If Zepp App has HR graph but Health Connect has only steps, UI/admin/debug say exactly that.
- Full Zepp HR history is considered solved only when either Health Connect exposes Zepp HR rows or a real direct Zepp SDK/API route is implemented.

## Verification commands

Mobile:

```text
cd app
flutter analyze
flutter test
```

Android build if native Health Connect code changes:

```text
cd app/android
./gradlew compileDebugKotlin
```

Server/admin, depending on changed area:

```text
cd server/runtime
npm test
npm run build
```

```text
cd server/admin_panel
npm run build
```

Device verification:

```text
adb devices -l
adb logcat -c
# open Zepp, force watch sync manually
# open Watch Guard, trigger Health sync manually
adb logcat -d | grep -i -E 'WG_HC|WatchGuard|health|zepp|huami|pulse|heart|steps'
```

Admin verification:

- Open the target device detail page.
- Use `linked` scope first.
- Set a narrow time window around the Zepp sync.
- Check `Health samples` tab:
  - steps-only rows have `HR = -`;
  - HR rows have real timestamps;
  - source/source package identify Health Connect/Zepp where available.
- Check map:
  - HR badges are only shown for real HR rows;
  - steps-only rows use steps labels, not bpm labels.
- Check inspector:
  - nearest health does not imply fresh HR when only steps updated.
- Check generic `Health Chunks`:
  - raw `samples` are split correctly;
  - `summary.heartRateCount` does not increase for steps-only chunks.

## Open questions

- Does Zepp write HR to Health Connect immediately after watch sync, or only after a delayed/background export?
- Does Health Connect expose Zepp HR source package as `com.huami.watch.hmwatchmanager`, `android`, or something else on this Android 16 phone?
- Does Android 16 allow granting `READ_HEALTH_DATA_IN_BACKGROUND` to Watch Guard through the current permission flow?
- Is an official Zepp App SDK / partner access available, or should direct `zepp_app_sdk` be marked blocked for now?
- Do we need a user-visible admin filter for metric kind/source adapter, or is source/package/table display enough after mobile fix?

## Acceptance

- After a Zepp sync where steps update but HR does not, Watch Guard inserts a steps metric but does not create a new pulse point.
- After a Zepp sync where HR updates, Watch Guard inserts a pulse point with the HR measurement timestamp, not the steps timestamp.
- UI clearly shows whether the latest HR came from Zepp/Health Connect, Android phone steps, or no fresh HR.
- No rows are uploaded as `zepp_app_sdk` unless a real native Zepp SDK bridge produced them.
- Admin diagnostic window shows steps-only samples as steps-only rows and does not draw them as HR badges.
- Admin map/timeline/inspector still works with `single`, `linked` and `owner` scope filters.
- Xiaomi/Mi Fitness route still reads and uploads verified Health Connect HR.
