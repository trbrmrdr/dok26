# Zepp App SDK

Документ фиксирует phone-side Zepp SDK route.

## Route

```text
watch -> Zepp App on phone -> Zepp SDK bridge -> Watch Guard ingest
```

Watch-side application в этом route не используется.

## Source adapter

Основной adapter:

```text
zepp_app_sdk
```

Health Connect не должен быть обязательным для этого route.

Runtime-сессия Watch Guard всё равно должна спрашивать Health Connect для Zepp/Amazfit часов всегда, если Health Connect включён и доступен. Это отдельный системный слой:

- Health Connect rows сохраняются как `android_health_layer` / `android_health_background`;
- реальные Zepp SDK rows сохраняются как `zepp_app_sdk`;
- Health Connect success не отменяет попытку Zepp SDK/API, и Zepp SDK success не отменяет Health Connect read.

## Local device split

- `HAYLOU RT / LS05s` -> Haylou/FitCloud route, не Zepp App SDK.
- `Redmi Watch 5` -> Mi Fitness route, не Zepp App SDK.
- Amazfit / Zepp App watches -> target for `zepp_app_sdk`.

## Adapter map

- `zepp_app_sdk` - phone-side Zepp SDK bridge.
- `android_health_layer` - Android Health Connect system layer, always queried when available.
- `health_layer` - cross-platform system health fallback.
- `vendor_sdk` - generic vendor research path.
- `internal_app` - local research only.

## Health chunk contract

Endpoint:

```text
POST /api/mobile/health/chunks
```

Sample payload рядом:

- `docs/sdk/zepp-app-sdk/sample-health-chunk.json`

Minimal payload shape:

```json
{
  "deviceId": "server-device-id",
  "chunkKey": "health:first:last:count",
  "sourceAdapterId": "zepp_app_sdk",
  "samples": [
    {
      "t": "2026-04-30T04:00:00.000Z",
      "heartRateBpm": 84,
      "bloodOxygen": 97,
      "stepCount": 4200,
      "batteryPercent": 78,
      "source": "Zepp App SDK",
      "sampleMode": "sdk_sync",
      "zeppAccountId": "account-id",
      "zeppDeviceId": "device-id",
      "zeppAppVersion": "9.14.2",
      "sdkVersion": "unknown"
    }
  ]
}
```

Server normalizer accepts canonical keys:

- `hr`
- `spo2`
- `steps`
- `battery`

and Zepp-style keys:

- `heartRateBpm`
- `bloodOxygen`
- `stepCount`
- `batteryPercent`

## Bridge requirements

- Android/iOS native bridge owns the real Zepp SDK dependency.
- Flutter receives normalized packets through platform channel, or bridge posts through existing app upload flow.
- Source attribution stays `sourceAdapterId=zepp_app_sdk`.
- Original measurement timestamp must be preserved.
- If SDK exposes only synced history, store watch measurement time, Zepp App sync time and SDK read time separately where possible.

## Unknowns

- Does SDK expose live callbacks or only synced history?
- Does SDK require OAuth/account delegation, app binding or partner credentials?
- Which entities are available: latest HR, HR history, SpO2, steps, sleep, workouts, battery?
- Does SDK expose account/device identifiers and source timestamps?
- What background mode is supported on Android/iOS?

## Acceptance criteria

- A sample appears in `health_chunks` with `source_adapter_id=zepp_app_sdk`.
- Health Connect can be disabled and Zepp SDK sample still arrives.
- Sample contains original Zepp measurement time.
- App debug UI distinguishes Zepp SDK data from Health Connect data.
