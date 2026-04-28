# App Upload Phase Rules

## 1. Goal

Current app phase: make local collection continuously useful for server ingest.

The app must:

- collect GPS and watch/health data locally first;
- keep data in SQLite while network or server is unavailable;
- upload compact chunks when policy says they are ready;
- mark local rows as uploaded only after the server accepts the chunk;
- keep collection and upload as separate loops.

## 2. Upload Policy

Upload policy is stored in app settings, not hardcoded inside upload code.

Default policy:

- upload interval: `1 minute`;
- forced pending age: `1 minute`;
- target chunk size: `15 records`;
- max chunk size: `30 records`.

Rules:

- if pending count reaches target chunk size, upload immediately on the next upload tick;
- if the oldest pending record is older than forced pending age, upload even one or two records;
- never wait for a full 15-30 record chunk forever;
- max server chunk size stays `30`, because current ingest endpoints enforce that limit;
- the forced age must stay configurable for future server-controlled policy.

## 3. GPS Collection

GPS collection should be frequent, but writing and uploading must avoid useless noise.

Rules:

- GPS interval, target accuracy, poor-accuracy retry, min distance, and upload age are independent settings;
- poor accuracy should trigger faster retry;
- good accuracy uses the normal GPS interval;
- upload code must not block GPS collection;
- if only two coordinates arrive over a long time, upload them as a valid small chunk.

## 4. Health And Watch Collection

Health Connect, BLE, and future SDK/vendor data all enter local storage before upload.

Rules:

- Health Connect / BLE samples are uploaded as `health_chunks`;
- samples may contain partial fields: heart rate, SpO2, steps, or battery;
- partial data is still useful and must not block waiting for a complete health packet;
- Health Connect rate-limit/backoff remains separate from server upload policy.

## 5. Local Outbox Contract

Local rows are the outbox.

Required local upload fields:

- local row id;
- measured/recorded time;
- received time;
- source adapter id;
- upload state: `queued`, `uploading`, `uploaded`, `failed`;
- future fields: attempts, last error, last attempt time, uploaded time.

Current implementation may start with `upload_state`, but new upload code must be written so those future fields can be added without changing server payloads.

## 6. Server Contract

Use existing MVP endpoints:

- `POST /api/devices/register`;
- `POST /api/ingest/location-chunk`;
- `POST /api/ingest/health-chunk`;
- `POST /api/ingest/runtime-log-chunk`;
- `POST /api/ingest/device-snapshot`.

Chunk payloads stay compact:

- location points: `t`, `lat`, `lon`, `acc`, `p`;
- health samples: `t`, `hr`, `spo2`, `steps`, `battery`, `source`, `pkg`;
- logs: `t`, `level`, `scope`, `message`, `context`.

## 7. Future Server-Controlled Policy

Server policy will later override local defaults.

Policy fields to support:

- GPS interval;
- GPS target accuracy;
- poor-accuracy retry interval;
- GPS min distance for save;
- upload interval;
- forced pending age;
- target chunk size;
- max chunk size;
- Health Connect background cadence;
- feature flags for GPS, Health Connect, BLE, and upload.

Until server policy exists, local settings are the source of truth.
