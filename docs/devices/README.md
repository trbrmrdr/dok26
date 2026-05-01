# Devices lab

Папка для исследования реальных телефонов, часов, companion-приложений и SDK routes.

## Структура

- `inventory/` - человекочитаемые карточки устройств и выводы.
- `scripts/` - повторяемые adb/sqlite scripts.
- `captures/` - сырые снимки устройств и приложений; исключены из git.

## Базовый workflow

```bash
docs/devices/scripts/adb_device_profile.sh <serial> <out_dir>
docs/devices/scripts/adb_haylou_probe.sh <serial> <out_dir> [package] [watch_mac]
docs/devices/scripts/adb_haylou_root_pull.sh <serial> <out_dir>
docs/devices/scripts/sqlite_haylou_summary.sh <db_path>
docs/devices/scripts/adb_watch_logcat.sh <serial>
docs/devices/scripts/adb_bt_hci_snoop.sh <serial> <status|enable|disable|restart>
```

Если `out_dir` не передан, scripts должны писать в `docs/devices/captures/...`.

## Данные и безопасность

`captures/` исключены из git, потому что там могут быть:

- токены;
- персональные данные;
- Bluetooth dumps;
- SQLite databases;
- APK/APKTool dumps;
- сырые бинарные файлы.

В git должны попадать только очищенные выводы и выводы, нужные для понимания интеграции.

## Текущий основной кейс

- phone: `Redmi Note 8T`
- serial: `147734e1`
- root: `su` works, `adb root` does not
- companion app: `com.yingsheng.hayloufun` / `Haylou Fun`
- watch: `HAYLOU RT`
- project/model code: `LS05s`
- firmware: `V21.01.004.2.1.1.3.51`
- BLE address: `20:1B:88:F8:99:F4`

Подробности:

- [Haylou watch notes](inventory/haylou_watch_notes.md)
- [Redmi Note 8T](inventory/redmi_note_8t_147734e1.md)

SDK-level выводы по Haylou/FitCloud нужно переносить в [Haylou FitCloud SDK](../sdk/haylou-fitcloud.md).
