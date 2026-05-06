# Devices lab

Папка для исследования реальных телефонов, часов, companion-приложений и SDK routes.

## Структура

- `inventory/` - человекочитаемые карточки устройств и выводы.
- `scripts/` - повторяемые adb/sqlite scripts.
- `captures/` - сырые снимки устройств и приложений; исключены из git.

## Базовый workflow

```bash
docs/devices/scripts/db_devices_list.sh
docs/devices/scripts/db_device_counts.sh --device-id <server_device_id>
docs/devices/scripts/db_device_export.sh --device-id <server_device_id>
docs/devices/scripts/adb_device_capture.sh
docs/devices/scripts/adb_device_profile.sh <serial> <out_dir>
docs/devices/scripts/adb_haylou_probe.sh <serial> <out_dir> [package] [watch_mac]
docs/devices/scripts/adb_haylou_root_pull.sh <serial> <out_dir>
docs/devices/scripts/sqlite_haylou_summary.sh <db_path>
docs/devices/scripts/adb_watch_logcat.sh <serial>
docs/devices/scripts/adb_bt_hci_snoop.sh <serial> <status|enable|disable|restart>
```

Если `out_dir` не передан, scripts должны писать в `docs/devices/captures/...`.

## Server DB research workflow

Когда телефон не подключён, но нужно понять, что уже дошло до сервера, использовать DB scripts:

```bash
docs/devices/scripts/db_devices_list.sh
docs/devices/scripts/db_device_counts.sh --device-id 00058W --scope single
docs/devices/scripts/db_device_export.sh --device-id 00058W --scope single
```

Назначение:

- `db_devices_list.sh` - показывает серверные `device_id`, owner, label, app version, package и быстрые counts по GPS/health/runtime/snapshots.
- `db_device_counts.sh` - по выбранному `device_id` показывает объёмы chunks, expanded samples/events/points, HR samples, steps samples и разбивку по `source_adapter_id`.
- `db_device_export.sh` - выгружает всё по выбранному `device_id` в split-export папку внутри `docs/devices/db/local/<devices.id>/`.

Главный идентификатор для исследования - короткий серверный `devices.id`, который виден в админке и сохраняется при обновлении приложения. Не начинать экспорт с `stable_device_key`: он нужен для группировки, но рабочий research/export выбирает конкретный `devices.id`, потому что у одного физического телефона могут быть разные server device rows и разные версии приложения.

Полезные варианты:

```bash
docs/devices/scripts/db_device_counts.sh --device-id 00058W --scope owner
docs/devices/scripts/db_device_counts.sh --device-id 00058W --from "2026-05-06T00:00:00Z"
docs/devices/scripts/db_device_export.sh --device-id 00058W --scope owner --from "2026-05-06T00:00:00Z"
docs/devices/scripts/db_device_export.sh --device-id 00058W --out /tmp/device-00058W.json
docs/devices/scripts/db_device_export.sh --device-id 00058W --last-days 2 --all-app-versions
docs/devices/scripts/db_device_counts.sh --device-id 00058W --last-days 2 --latest-app-versions 1
docs/devices/scripts/db_device_export.sh --device-id 00058W --last-days 2 --latest-app-versions 2
docs/devices/scripts/db_device_export.sh --device-id 00058W --app-version "1.0.1+51"
docs/devices/scripts/db_device_export.sh --device-id 00058W --package-name "watch_guard_flutter"
```

`--scope single` берёт только выбранный device row. `--scope owner` берёт все devices того же owner; это полезно, когда один физический телефон/профиль создал несколько server device rows.

Фильтры версии работают так же, как в админке: effective source version считается как `source_app_version` из chunk/snapshot, а если поле пустое - fallback на текущий `devices.app_version`. Для package используется тот же fallback: `source_package_name` -> `devices.package_name`.

Типовой сценарий для анализа часов без телефона:

```bash
docs/devices/scripts/db_devices_list.sh --limit 20
docs/devices/scripts/db_device_counts.sh --device-id <devices.id> --last-days 2 --all-app-versions
docs/devices/scripts/db_device_export.sh --device-id <devices.id> --last-days 2 --all-app-versions
```

Если нужно сравнить поведение до и после обновления приложения, использовать `--latest-app-versions 2` или явный `--app-version`.

Split-export содержит маленький `manifest.json` и отдельные файлы по слоям: `runtime_events.json`, `runtime_log_chunks.json`, `health_samples.json`, `health_chunks.json`, `gps_points.json`, `location_chunks.json`, `device_snapshots.json`, `devices.json`. Для анализа сначала открывать `manifest.json`, потом только нужный слой. Старый режим одним большим файлом доступен через `--single-file`.

Скрипты читают DB-настройки из `server/runtime/.env`, либо из переменных `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `DB_SSL`, `DB_SCHEMA`. Сырые JSON exports остаются в ignored `docs/devices/db/local/`; в git переносить только очищенные выводы и выводы анализа.

## Универсальный capture workflow

Для новой live-проверки телефона сначала запускать:

```bash
docs/devices/scripts/adb_device_capture.sh
```

Скрипт:

- показывает `adb devices -l` и даёт выбрать телефон, если serial не передан;
- создаёт timestamp-папку в `docs/devices/captures/device_capture_<serial>_<time>/`;
- сохраняет device identity, состояние батареи/питания/времени;
- сохраняет Watch Guard package, permissions, appops, process/run-as tree;
- сохраняет Health Connect package/entry points, location/GPS state, Bluetooth state, jobs/alarms;
- сохраняет known companion packages для Zepp/Amazfit, Xiaomi/Mi Fitness, Haylou/FitCloud;
- сохраняет filtered logcat по Watch Guard, Health Connect, GPS, upload, companion apps и watch SDK словам;
- по умолчанию сохраняет текущий screenshot телефона.

Частые варианты:

```bash
docs/devices/scripts/adb_device_capture.sh --serial 147734e1 --since "30 minutes ago"
docs/devices/scripts/adb_device_capture.sh --serial 2311DRK48G --live-seconds 45 --full-logcat
docs/devices/scripts/adb_device_capture.sh --serial 2311DRK48G --no-screenshot
```

Default capture не чистит logcat. Для сценария "сначала очистить лог, потом 45 секунд воспроизводить sync" использовать:

```bash
docs/devices/scripts/adb_device_capture.sh --serial 2311DRK48G --clear-logcat --live-seconds 45
```

Перед добавлением выводов в git нужно переносить только очищенные факты в `docs/logs/` или `docs/devices/inventory/`, а raw capture оставлять в ignored `captures/`.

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
