#!/usr/bin/env bash
set -euo pipefail

SERIAL="${1:-}"
OUT_DIR="${2:-}"
PACKAGE="${3:-com.example.watch_guard_flutter}"

ADB=(adb)
if [[ -n "${SERIAL}" ]]; then
  ADB+=( -s "${SERIAL}" )
fi

if [[ -z "${OUT_DIR}" ]]; then
  stamp="$(date +%Y%m%d_%H%M%S)"
  safe_serial="${SERIAL:-default}"
  OUT_DIR="./docs/devices/captures/watch_guard_permissions_${safe_serial}_${stamp}"
fi

mkdir -p "${OUT_DIR}"

run_to_file() {
  local name="$1"
  shift
  echo "==> ${name}"
  "${ADB[@]}" shell "$@" > "${OUT_DIR}/${name}.txt" 2>&1 || true
}

run_to_file "device_profile" "
echo model=\$(getprop ro.product.model)
echo manufacturer=\$(getprop ro.product.manufacturer)
echo brand=\$(getprop ro.product.brand)
echo android_release=\$(getprop ro.build.version.release)
echo sdk=\$(getprop ro.build.version.sdk)
echo build=\$(getprop ro.build.display.id)
echo fingerprint=\$(getprop ro.build.fingerprint)
"

run_to_file "google_health_packages" "
pm list packages | grep -i -E 'google.android.gms|android.vending|google.android.apps.healthdata|healthconnect|health' || true
"

run_to_file "watch_guard_package" "dumpsys package ${PACKAGE}"
run_to_file "watch_guard_permission_summary" "
dumpsys package ${PACKAGE} | grep -n -i -E 'versionName|versionCode|targetSdk|minSdk|granted=.*(true|false)|android.permission.(ACCESS_FINE_LOCATION|ACCESS_COARSE_LOCATION|ACCESS_BACKGROUND_LOCATION|FOREGROUND_SERVICE|FOREGROUND_SERVICE_LOCATION|POST_NOTIFICATIONS)|android.permission.health|Health|health' || true
"

run_to_file "watch_guard_appops_location" "
appops get ${PACKAGE} ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION ACCESS_BACKGROUND_LOCATION || true
"

run_to_file "health_connect_package" "
dumpsys package com.google.android.apps.healthdata | grep -n -i -E 'Package \\[|versionName|versionCode|targetSdk|minSdk|enabled=|stopped=|hidden=|suspended=|installer|android.permission.health|Health|health' || true
"

run_to_file "health_connect_entry_points" "
cmd package resolve-activity --brief -a androidx.health.ACTION_HEALTH_CONNECT_SETTINGS || true
cmd package resolve-activity --brief -a android.health.connect.action.HEALTH_HOME_SETTINGS || true
cmd package resolve-activity --brief -a android.health.connect.action.MANAGE_HEALTH_PERMISSIONS || true
"

run_to_file "location_system_state" "
settings get secure location_mode || true
cmd location is-location-enabled || true
"

echo "Done. Output: ${OUT_DIR}"
