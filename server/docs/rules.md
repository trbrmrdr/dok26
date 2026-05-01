# Server rules

Сервер должен оставаться компактным и source-agnostic. Mobile app, Health Connect, BLE, Haylou/FitCloud, Zepp и будущие vendor SDK сходятся в нормализованные chunk-контракты.

## Общие правила

- Route module валидирует HTTP и вызывает service.
- SQL живёт в service/helper, а не разрастается внутри route.
- Core filters и relations должны быть явными колонками.
- JSONB допустим для контролируемых расширений: `meta`, `raw`, `summary`, `events`, `samples`, `points`.
- Ingest endpoints должны быть идемпотентными.
- Исходные временные метки устройства/провайдера сохраняются; серверное время не заменяет `measured_at`, кроме случая, когда источник вообще не дал timestamp.
- Сервер не должен диктовать мобильному приложению внутреннюю UI/runtime архитектуру.

## Identity

`devices.id` создаёт сервер.

`stable_device_key` обозначает стабильную identity устройства/установки в нашей системе. Диагностические поля не должны сами создавать новое устройство при обычном обновлении приложения:

- `app_version`;
- `package_name`;
- `vendor`;
- `model`;
- `os_version`;
- `platform`;
- `device_kind`;
- `capabilities`;
- `permission_state`;
- `meta`.

Per-device key хранится в `device_keys` как prefix + hash, а не как открытый секрет.

## Ingest

Mobile ingest принимает chunks:

- location chunks;
- health chunks;
- runtime log chunks;
- device snapshots.

Повторный upload того же `chunk_key` не должен создавать дубль.

## Admin

Админка является рабочим инструментом разработки и диагностики. Она должна показывать не только generic CRUD, но и device detail, linked device scopes, charts, map и runtime diagnostics.
