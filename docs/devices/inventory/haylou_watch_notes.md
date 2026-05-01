# Haylou Watch Notes

## Confirmed Identity

- marketing name: `HAYLOU RT`
- project/model code: `LS05s`
- BLE address: `20:1B:88:F8:99:F4`
- firmware: `V21.01.004.2.1.1.3.51`
- battery from app state: `95`
- recent heart rate from app state: `104`
- companion app: `Haylou Fun` / `com.yingsheng.hayloufun`
- OEM tag inside token/app state: `LIESHENG`
- BLE MTU: `242`

## Local Storage

Текущее состояние и связка устройства уже подтверждены локально:

- `shared_prefs/haylou_sp_common.xml`
  - `last_connect_mac`
  - `watch_firmware_version`
  - `watch_recent_heartrate`
  - `watch_batt`
- `files/mmkv/mmkv.default`
  - `fb_device_projectNo=LS05s`
  - `fb_device_code=02_06`
  - `fb_device_connect_tag`
  - `key_watch_step_query_time`
- `databases/haylou_db_HAYLOU_FUNu29TLxAy4253`
  - `BOUNDED_DEVICE`
  - `HEART_RATE_DATA_ENTITY`
  - `STEP_DATA_ENTITY`
  - `SPORT_ENTITY`
  - `SLEEP_DATA_ENTITY`
  - `SP_O2_ENTITY`
  - `STRESS_ENTITY`
  - `USER_INFO`
- `shared_prefs/token.xml`
  - лежит JWT access token;
  - из payload уже видно `appId=HAYLOU_FUN`, `oemId=LIESHENG`, отдельные `userId/deviceId`.

## Stored Data Shape

Что уже есть в SQLite:

- `BOUNDED_DEVICE`
  - `NAME=HAYLOU RT`
  - `PID=6`
  - `TYPE=2`
- `HEART_RATE_DATA_ENTITY`
  - 1 запись за `2026-04-11`
  - `ITEMS` на `144` слота
  - дневной `max/min/avg`
- `STEP_DATA_ENTITY`
  - 1 запись за `2026-04-11`
  - `ITEMS` на `24` слота
  - total steps/distance/kcal
- `SPORT_ENTITY`
  - 1 тренировка `2026-04-12 17:16:10 -> 17:20:23`
  - `25` heart-rate samples
  - `avg=99`, `max=108`, `min=74`
- `SP_O2_ENTITY`, `STRESS_ENTITY`, `SLEEP_DATA_ENTITY`
  - таблицы есть, но на текущем снимке пустые

## Working Model

- часы общаются по `BLE GATT` с `Haylou Fun`;
- app держит сервисный слой `WatchComService` и companion hooks;
- текущие статусы пишет в `shared_prefs/MMKV`;
- историю пишет в `Room/SQLite`;
- app умеет синкать данные в `Health Connect`;
- фактическая запись в `Health Connect` закрыта внутренним флагом `is_bind_google_health`;
- текущий снимок Health Connect показывает `0` строк от `com.yingsheng.hayloufun`, хотя Zepp и Mi Fitness уже пишут данные в ту же базу;
- app почти наверняка общается с backend через `OkHttp/Retrofit`;
- в APK найдены следы `Firebase/GCP`, в том числе `haylou-fun.appspot.com`.

## What This Means

- читать пульс из web напрямую нельзя;
- главный технический шлюз сейчас не часы, а `Haylou Fun`;
- production-путь L1 возможен только после ручной привязки Haylou Fun к Health Connect и реального экспорта строк Haylou в системную базу;
- если Haylou Fun не экспортирует, нужен отдельный L2 BLE-протокол, а текущий generic GATT collector для LS05s недостаточен;
- для MVP нам нужен свой ingestion слой по модели:
  `watch -> companion app/native bridge -> local storage -> наш сервер`;
- web-интерфейс потом читает уже наш сервер, а не BLE напрямую.

## Next Checks

1. В Haylou Fun открыть third-party sync / `Sync to Health Connect`, выдать все write permissions и обновить данные часов.
2. Повторить `docs/devices/scripts/adb_haylou_root_pull.sh` и `docs/devices/scripts/sqlite_healthconnect_summary.sh`, проверить строки от `com.yingsheng.hayloufun`.
3. Снять `docs/devices/scripts/adb_watch_logcat.sh` при открытии экранов пульса, сна и ручного измерения.
4. Включить `docs/devices/scripts/adb_bt_hci_snoop.sh` и поймать низкоуровневый BLE обмен.
5. Отдельно проверить сетевой трафик app и SSL pinning.
