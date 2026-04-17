# 08. Минимальные payload'ы и поля

Это не SQL-схема, а компактный контракт полей для мобильной части.

## 1. Регистрация телефона

```json
{
  "phone_id": "ph_xxx",
  "platform": "android",
  "app_version": "1.0.0",
  "device_model": "Redmi Note 8T",
  "root_enabled": true
}
```

## 2. Регистрация часов

```json
{
  "device_id": "wd_xxx",
  "phone_id": "ph_xxx",
  "user_id": "usr_xxx",
  "source_type": "vendor_sdk",
  "vendor": "haylou",
  "model": "LS05s",
  "firmware": "V21.01.004.2.1.1.3.51",
  "bluetooth_name": "HAYLOU RT",
  "status": "connected"
}
```

## 3. Vital sample

```json
{
  "sample_id": "vs_xxx",
  "phone_id": "ph_xxx",
  "user_id": "usr_xxx",
  "device_id": "wd_xxx",
  "metric_type": "heart_rate",
  "measured_at": "2026-04-15T10:14:00Z",
  "recorded_at_phone": "2026-04-15T10:14:12Z",
  "value_num": 84,
  "unit": "bpm",
  "source_layer": "vendor_sdk"
}
```

## 4. Location sample

```json
{
  "sample_id": "loc_xxx",
  "phone_id": "ph_xxx",
  "user_id": "usr_xxx",
  "device_id": "wd_xxx",
  "measured_at": "2026-04-15T10:15:00Z",
  "latitude": 55.7558,
  "longitude": 37.6176,
  "accuracy_m": 120,
  "source_layer": "phone_gps"
}
```

## 5. Device state

```json
{
  "phone_id": "ph_xxx",
  "user_id": "usr_xxx",
  "device_id": "wd_xxx",
  "status": "connected",
  "battery_pct": 95,
  "last_seen_at": "2026-04-15T10:15:03Z",
  "active_layers": ["health_layer", "vendor_sdk"]
}
```

## 6. App event

```json
{
  "event_id": "ev_xxx",
  "phone_id": "ph_xxx",
  "user_id": "usr_xxx",
  "event_type": "app_restarted",
  "created_at": "2026-04-15T10:00:00Z",
  "payload": {
    "reason": "boot_completed"
  }
}
```

## Минимальный набор полей, который нужен почти везде

- `phone_id`
- `user_id`
- `device_id`
- `source_layer`
- `created_at` или `measured_at`

Этого достаточно, чтобы потом нормально спроектировать SQL без разрастания.

