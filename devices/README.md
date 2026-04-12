# Devices Lab

Папка для исследования реальных телефонов, часов и companion-приложений.

Цели:

- быстро определить модель телефона и подключённых часов;
- понять, какое приложение реально общается с устройством;
- снимать повторяемые diagnostics/logcat;
- фиксировать, где искать пульс, геоданные и статусы синхронизации.

Структура:

- `scripts/`
  - повторяемые `adb`-скрипты;
- `captures/`
  - сырые снимки конкретных устройств и сессий;
- `inventory/`
  - человекочитаемые карточки по устройствам и выводы.

Базовый workflow:

1. `scripts/adb_device_profile.sh <serial> <out_dir>`
   - снимает профиль телефона, Bluetooth и sensorservice.
2. `scripts/adb_haylou_probe.sh <serial> <out_dir> [package] [watch_mac]`
   - снимает package dump, permissions, BLE/GATT summary по companion app.
3. `scripts/adb_haylou_root_pull.sh <serial> <out_dir>`
   - под `su` вытаскивает внутренние `SQLite/MMKV/shared_prefs`.
4. `scripts/sqlite_haylou_summary.sh <db_path>`
   - печатает краткую схему и содержимое локальной Haylou DB.
5. `scripts/adb_watch_logcat.sh <serial>`
   - живой logcat для BLE/Haylou activity.
6. `scripts/adb_bt_hci_snoop.sh <serial> <status|enable|disable|restart>`
   - включает или выключает Bluetooth HCI snoop для низкоуровневого BLE анализа.

Замечание по данным:

- `captures/` исключены из git, потому что там могут оказаться токены, персональные данные и сырые бинарные дампы.

Текущий кейс:

- телефон: `Redmi Note 8T`
- serial: `147734e1`
- root: через `su` работает, `adb root` не работает
- companion app: `com.yingsheng.hayloufun` / `Haylou Fun`
- часы: `HAYLOU RT`
- project/model code: `LS05s`
- firmware: `V21.01.004.2.1.1.3.51`
- BLE address: `20:1B:88:F8:99:F4`
- уже найдены локальные данные:
  - `shared_prefs` с текущими статусами;
  - `MMKV` с кодом модели и состоянием соединения;
  - `Room/SQLite` с таблицами `HEART_RATE_DATA_ENTITY`, `STEP_DATA_ENTITY`, `SPORT_ENTITY` и др.
