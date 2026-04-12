#!/usr/bin/env bash
set -euo pipefail

SERIAL="${1:-}"
if [[ -z "${SERIAL}" ]]; then
  echo "Usage: $0 <serial>" >&2
  exit 1
fi

echo "Watching logcat for BLE/Haylou activity on ${SERIAL}"
echo "Press Ctrl+C to stop"

adb -s "${SERIAL}" logcat | grep --line-buffered -i -E 'haylou|liesheng|bluetoothgatt|bluetooth|bt_gatt|gattservice|watchcomservice'

