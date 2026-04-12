#!/usr/bin/env bash
set -euo pipefail

SERIAL="${1:-}"
OUT_DIR="${2:-}"
PACKAGE="${3:-com.yingsheng.hayloufun}"

if [[ -z "${SERIAL}" ]]; then
  echo "Usage: $0 <serial> [out_dir] [package]" >&2
  exit 1
fi

if [[ -z "${OUT_DIR}" ]]; then
  OUT_DIR="./captures/${SERIAL}"
fi

mkdir -p "${OUT_DIR}"

run_to_file() {
  local name="$1"
  shift
  echo "==> ${name}"
  adb -s "${SERIAL}" shell "$@" > "${OUT_DIR}/${name}.txt"
}

run_to_file "haylou_package_paths" "pm path ${PACKAGE}"
run_to_file "haylou_resolve_activity" "cmd package resolve-activity --brief ${PACKAGE}"
run_to_file "haylou_package_dump" "dumpsys package ${PACKAGE}"

run_to_file "haylou_permission_summary" "
dumpsys package ${PACKAGE} | grep -n -i -E 'versionName|versionCode|targetSdk|minSdk|android.permission.(BODY_SENSORS|ACTIVITY_RECOGNITION|ACCESS_FINE_LOCATION|ACCESS_COARSE_LOCATION|ACCESS_BACKGROUND_LOCATION|BLUETOOTH|BLUETOOTH_ADMIN|BLUETOOTH_CONNECT|BLUETOOTH_SCAN|POST_NOTIFICATIONS|FOREGROUND_SERVICE|WAKE_LOCK)|Health|health' || true
"

run_to_file "haylou_bt_summary" "
dumpsys bluetooth_manager | grep -n -i -A 8 -B 8 'com.yingsheng.hayloufun\\|20:1B:88:F8:99:F4' || true
"

echo "Done. Output: ${OUT_DIR}"
