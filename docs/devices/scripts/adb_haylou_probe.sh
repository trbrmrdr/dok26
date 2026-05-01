#!/usr/bin/env bash
set -euo pipefail

SERIAL="${1:-}"
OUT_DIR="${2:-}"
PACKAGE="${3:-com.yingsheng.hayloufun}"
WATCH_MAC="${4:-}"

if [[ -z "${SERIAL}" ]]; then
  echo "Usage: $0 <serial> [out_dir] [package] [watch_mac]" >&2
  exit 1
fi

if [[ -z "${OUT_DIR}" ]]; then
  OUT_DIR="./docs/devices/captures/${SERIAL}"
fi

mkdir -p "${OUT_DIR}"

BT_PATTERN="${PACKAGE}"
if [[ -n "${WATCH_MAC}" ]]; then
  BT_PATTERN="${BT_PATTERN}|${WATCH_MAC}"
fi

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
dumpsys bluetooth_manager | grep -n -i -E -A 8 -B 8 '${BT_PATTERN}' || true
"

echo "Done. Output: ${OUT_DIR}"
