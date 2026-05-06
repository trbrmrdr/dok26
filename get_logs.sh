# node --check docs/devices/scripts/db_research.js
# bash -n docs/devices/scripts/db_devices_list.sh
# bash -n docs/devices/scripts/db_device_counts.sh
# bash -n docs/devices/scripts/db_device_export.sh
# docs/devices/scripts/db_devices_list.sh --limit 5
docs/devices/scripts/db_device_counts.sh --device-id 00058W --last-days 2 --latest-app-versions 2

# docs/devices/scripts/db_device_counts.sh --device-id 00058W --last-days 2 --all-app-versions

# docs/devices/scripts/db_device_counts.sh --device-id 00058W --last-days 2 --latest-app-versions 2 --single-file
# docs/devices/scripts/db_device_counts.sh --device-id 00058W --last-days 2 --latest-app-versions 1
# docs/devices/scripts/db_device_export.sh --device-id 00058W --last-days 2 --latest-app-versions 1 --out /tmp/watch_guard_device_export_latest_version.json