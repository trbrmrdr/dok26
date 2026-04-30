# Zepp App SDK bridge

This integration is for the phone-side Zepp SDK path.

Target route:

`watch -> Zepp App on phone -> Zepp SDK bridge -> Watch Guard /mobile/health/chunks`

No watch-side application is used in this route.

## Scope

The SDK bridge should read data that Zepp App already received from the watch, then map it to the
existing Watch Guard health chunk contract.

Primary source adapter:

`zepp_app_sdk`

## Health chunk contract

Use the existing endpoint:

`POST /api/mobile/health/chunks`

Minimal payload:

```json
{
  "device": {
    "stableDeviceKey": "zepp-app:account-id:device-id",
    "deviceKind": "watch",
    "platform": "android",
    "vendor": "Amazfit",
    "model": "Amazfit watch",
    "packageName": "com.huami.watch.hmwatchmanager",
    "capabilities": {
      "zeppAppSdk": true,
      "heartRate": true,
      "spo2": true,
      "steps": true,
      "sleep": true,
      "workouts": true
    }
  },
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
  ],
  "meta": {
    "source": "zepp_app_sdk",
    "zeppAccountId": "account-id",
    "zeppDeviceId": "device-id",
    "zeppAppVersion": "9.14.2",
    "sdkVersion": "unknown"
  }
}
```

The server normalizer accepts both canonical keys (`hr`, `spo2`, `steps`, `battery`) and Zepp-style
keys (`heartRateBpm`, `bloodOxygen`, `stepCount`, `batteryPercent`).

## Bridge requirements

- Android/iOS native bridge owns the real Zepp SDK dependency.
- Flutter receives normalized packets through a platform channel or the SDK bridge posts directly to the server.
- Source attribution must stay `sourceAdapterId=zepp_app_sdk`.
- Health Connect must not be required for this route.
- If the SDK only exposes history after Zepp App sync, store the original measurement timestamp, not the read timestamp.

## First checks

1. Confirm which SDK callback or API method exposes latest heart rate / SpO2 / steps.
2. Confirm whether SDK provides live callback, sync-complete callback, or only pull/history API.
3. Confirm available identifiers: account id, device id, model, firmware, app version, SDK version.
4. Post one sample to `/api/mobile/health/chunks` and verify `health_chunks.source_adapter_id=zepp_app_sdk`.
