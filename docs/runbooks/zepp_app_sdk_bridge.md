# Zepp App SDK bridge plan

Date: 2026-04-30

Goal: collect watch data through Zepp App / phone SDK, without depending on Health Connect freshness.

## Route

`watch -> Zepp App on phone -> Zepp SDK bridge -> Watch Guard ingest`

This route does not install or run any watch-side application.

## Current local device split

- `HAYLOU RT / LS05s`: Haylou Fun route, not Zepp App SDK.
- `Redmi Watch 5`: Mi Fitness route, not Zepp App SDK.
- Amazfit / Zepp App watches: target for `zepp_app_sdk`.

## Adapter map

- `zepp_app_sdk`: phone-side Zepp SDK bridge.
- `android_health_layer`: Android Health Connect fallback.
- `health_layer`: cross-platform system health fallback.
- `vendor_sdk`: BLE/vendor research path for non-Zepp devices.
- `internal_app`: local research only.

## Work plan

1. Keep `zepp_app_sdk` as a first-class adapter in the app.
2. Connect the real Android/iOS Zepp SDK in native code when SDK artifacts are available.
3. Normalize SDK data into `DeviceVitalRecord`, `DeviceMetricRecord`, or direct health chunk JSON.
4. Preserve original measurement timestamps from Zepp, not only read/sync timestamps.
5. Post to existing endpoint:
   - `POST /api/mobile/health/chunks`
   - `sourceAdapterId = "zepp_app_sdk"`
6. Measure freshness:
   - watch measurement time;
   - Zepp App sync time;
   - SDK callback/read time;
   - server receive time.
7. Keep Health Connect enabled only as fallback/diagnostic source.

## Unknowns to resolve in the SDK context

- Does SDK expose live data callbacks or only synced history?
- Does SDK require user OAuth/account delegation, local app binding, or partner credentials?
- Which entities are available: latest HR, HR history, SpO2, steps, sleep, workouts, battery?
- Does SDK expose device/account identifiers and source timestamps?
- What background mode is supported on Android/iOS?

## Acceptance criteria

- A sample appears in `health_chunks` with `source_adapter_id=zepp_app_sdk`.
- Health Connect can be disabled and the Zepp SDK sample still arrives.
- The sample contains original measurement time from Zepp data.
- The app debug UI can distinguish Zepp SDK data from Health Connect data.
