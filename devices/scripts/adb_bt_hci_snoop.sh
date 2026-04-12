#!/usr/bin/env bash
set -euo pipefail

SERIAL="${1:-}"
ACTION="${2:-status}"

if [[ -z "${SERIAL}" ]]; then
  echo "Usage: $0 <serial> <status|enable|disable|restart>" >&2
  exit 1
fi

ADB=(adb -s "${SERIAL}")

run_root() {
  "${ADB[@]}" shell su -c "$1"
}

case "${ACTION}" in
  status)
    echo "[secure.bluetooth_hci_log]"
    "${ADB[@]}" shell settings get secure bluetooth_hci_log || true
    echo
    echo "[persist.bluetooth.btsnooplogmode]"
    "${ADB[@]}" shell getprop persist.bluetooth.btsnooplogmode || true
    echo
    echo "[note]"
    echo "On some OEM builds a Bluetooth restart is required after enable/disable."
    ;;
  enable)
    run_root "settings put secure bluetooth_hci_log 1; setprop persist.bluetooth.btsnooplogmode full"
    echo "Bluetooth HCI snoop logging enabled."
    echo "If logs do not start immediately, run: $0 ${SERIAL} restart"
    ;;
  disable)
    run_root "settings put secure bluetooth_hci_log 0; setprop persist.bluetooth.btsnooplogmode disabled"
    echo "Bluetooth HCI snoop logging disabled."
    echo "If needed, run: $0 ${SERIAL} restart"
    ;;
  restart)
    run_root "svc bluetooth disable; sleep 2; svc bluetooth enable"
    echo "Bluetooth restarted."
    ;;
  *)
    echo "Unknown action: ${ACTION}" >&2
    exit 1
    ;;
esac
