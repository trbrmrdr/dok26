#!/usr/bin/env bash
set -euo pipefail

SERIAL="${1:-}"
OUT_DIR="${2:-}"

if [[ -z "${SERIAL}" ]]; then
  echo "Usage: $0 <serial> [out_dir]" >&2
  exit 1
fi

if [[ -z "${OUT_DIR}" ]]; then
  OUT_DIR="./docs/devices/captures/${SERIAL}"
fi

mkdir -p "${OUT_DIR}"

run_to_file() {
  local name="$1"
  shift
  echo "==> ${name}"
  adb -s "${SERIAL}" shell "$@" > "${OUT_DIR}/${name}.txt"
}

{
  echo "captured_at=$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "serial=${SERIAL}"
  echo "adb=$(which adb)"
} > "${OUT_DIR}/capture_meta.txt"

run_to_file "device_identity" '
echo "[identity]"
getprop ro.product.manufacturer
getprop ro.product.model
getprop ro.product.device
getprop ro.build.version.release
getprop ro.build.version.sdk
getprop ro.miui.ui.version.name
echo
echo "[bluetooth_name]"
settings get secure bluetooth_name
settings get global device_name
settings get secure bluetooth_address
'

run_to_file "relevant_packages" '
pm list packages | grep -i -E "haylou|wear|health|mi fit|zepp|watch|fitness|bluetooth" | sed -n "1,200p"
'

run_to_file "bluetooth_manager" 'dumpsys bluetooth_manager'
run_to_file "sensorservice" 'dumpsys sensorservice'

echo "Done. Output: ${OUT_DIR}"
