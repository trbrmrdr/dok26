#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../../.." && pwd)"

ADB_BIN="${ADB:-adb}"
SERIAL=""
OUT_DIR=""
PACKAGE="com.example.watch_guard_flutter"
SINCE="2 hours ago"
LIVE_SECONDS="0"
FULL_LOGCAT="0"
SCREENSHOT="1"
CLEAR_LOGCAT="0"

usage() {
  cat <<EOF
Usage: $0 [options]

Collect a repeatable Android device capture for Watch Guard health/GPS/SDK work.

Options:
  -s, --serial <serial>       adb serial. If omitted, the script shows a menu.
  -o, --out-dir <dir>         output directory.
  -p, --package <package>     Watch Guard package. Default: ${PACKAGE}
      --since <time>          logcat -T value. Default: "${SINCE}"
                             Supports "30 minutes ago", "2 hours ago",
                             an exact logcat timestamp, or a line count.
      --live-seconds <n>      additionally capture live relevant logcat for n seconds.
      --full-logcat           include full recent logcat, not only filtered logs.
      --no-screenshot         skip screen capture.
      --clear-logcat          clear logcat before live capture. Not used by default.
  -h, --help                  show this help.

Examples:
  $0
  $0 --serial 147734e1 --since "30 minutes ago"
  $0 --serial 2311DRK48G --live-seconds 45 --full-logcat
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -s|--serial)
      SERIAL="${2:-}"
      shift 2
      ;;
    -o|--out-dir)
      OUT_DIR="${2:-}"
      shift 2
      ;;
    -p|--package)
      PACKAGE="${2:-}"
      shift 2
      ;;
    --since)
      SINCE="${2:-}"
      shift 2
      ;;
    --live-seconds)
      LIVE_SECONDS="${2:-0}"
      shift 2
      ;;
    --full-logcat)
      FULL_LOGCAT="1"
      shift
      ;;
    --no-screenshot)
      SCREENSHOT="0"
      shift
      ;;
    --clear-logcat)
      CLEAR_LOGCAT="1"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if ! command -v "${ADB_BIN}" >/dev/null 2>&1; then
  echo "adb not found. Set ADB=/path/to/adb or install Android platform tools." >&2
  exit 1
fi

select_device() {
  local devices=()
  local line serial state details index choice

  "${ADB_BIN}" devices -l >&2
  while IFS= read -r line; do
    [[ -z "${line}" ]] && continue
    [[ "${line}" == List* ]] && continue
    serial="$(printf '%s\n' "${line}" | awk '{print $1}')"
    state="$(printf '%s\n' "${line}" | awk '{print $2}')"
    [[ "${state}" != "device" ]] && continue
    devices+=("${line}")
  done < <("${ADB_BIN}" devices -l)

  if [[ "${#devices[@]}" -eq 0 ]]; then
    echo "No adb devices are connected and authorized." >&2
    exit 1
  fi
  if [[ "${#devices[@]}" -eq 1 ]]; then
    printf '%s\n' "${devices[0]}" | awk '{print $1}'
    return
  fi

  echo "Select adb device:" >&2
  index=1
  for details in "${devices[@]}"; do
    echo "  ${index}) ${details}" >&2
    index=$((index + 1))
  done
  printf "Device number: " >&2
  read -r choice
  if ! [[ "${choice}" =~ ^[0-9]+$ ]] ||
    [[ "${choice}" -lt 1 ]] ||
    [[ "${choice}" -gt "${#devices[@]}" ]]; then
    echo "Invalid device selection: ${choice}" >&2
    exit 1
  fi
  printf '%s\n' "${devices[$((choice - 1))]}" | awk '{print $1}'
}

if [[ -z "${SERIAL}" ]]; then
  SERIAL="$(select_device)"
fi

ADB_DEVICE=("${ADB_BIN}" -s "${SERIAL}")
SAFE_SERIAL="$(printf '%s' "${SERIAL}" | tr -c '[:alnum:]_.-' '_')"
STAMP="$(date +%Y%m%d_%H%M%S)"
if [[ -z "${OUT_DIR}" ]]; then
  OUT_DIR="${PROJECT_ROOT}/docs/devices/captures/device_capture_${SAFE_SERIAL}_${STAMP}"
fi
mkdir -p "${OUT_DIR}"

run_host_to_file() {
  local name="$1"
  shift
  echo "==> ${name}"
  "$@" > "${OUT_DIR}/${name}.txt" 2>&1 || true
}

run_shell_to_file() {
  local name="$1"
  shift
  echo "==> ${name}"
  "${ADB_DEVICE[@]}" shell "$@" > "${OUT_DIR}/${name}.txt" 2>&1 || true
}

relative_logcat_time() {
  local amount="$1"
  local unit="$2"
  if [[ "${unit}" == "minutes" ]]; then
    if date -v-1M "+%m-%d %H:%M:%S.000" >/dev/null 2>&1; then
      date -v-"${amount}"M "+%m-%d %H:%M:%S.000"
    else
      date -d "-${amount} minutes" "+%m-%d %H:%M:%S.000"
    fi
  else
    if date -v-1H "+%m-%d %H:%M:%S.000" >/dev/null 2>&1; then
      date -v-"${amount}"H "+%m-%d %H:%M:%S.000"
    else
      date -d "-${amount} hours" "+%m-%d %H:%M:%S.000"
    fi
  fi
}

LOGCAT_TIME_ARGS=()
RESOLVED_LOGCAT_TIME=""
build_logcat_time_args() {
  local spec="$1"
  local timestamp=""
  if [[ -z "${spec}" || "${spec}" == "all" ]]; then
    LOGCAT_TIME_ARGS=()
    RESOLVED_LOGCAT_TIME="all"
  elif [[ "${spec}" =~ ^[0-9]+$ ]]; then
    LOGCAT_TIME_ARGS=(-t "${spec}")
    RESOLVED_LOGCAT_TIME="last ${spec} lines"
  elif [[ "${spec}" =~ ^([0-9]+)[[:space:]]*(minute|minutes|min|mins|m)[[:space:]]*ago$ ]]; then
    timestamp="$(relative_logcat_time "${BASH_REMATCH[1]}" "minutes")"
    LOGCAT_TIME_ARGS=(-T "${timestamp}")
    RESOLVED_LOGCAT_TIME="${timestamp}"
  elif [[ "${spec}" =~ ^([0-9]+)[[:space:]]*(hour|hours|h)[[:space:]]*ago$ ]]; then
    timestamp="$(relative_logcat_time "${BASH_REMATCH[1]}" "hours")"
    LOGCAT_TIME_ARGS=(-T "${timestamp}")
    RESOLVED_LOGCAT_TIME="${timestamp}"
  else
    LOGCAT_TIME_ARGS=(-T "${spec}")
    RESOLVED_LOGCAT_TIME="${spec}"
  fi
}

run_logcat_filtered() {
  local name="$1"
  local pattern="$2"
  echo "==> ${name}"
  "${ADB_DEVICE[@]}" logcat -d -v threadtime "${LOGCAT_TIME_ARGS[@]}" 2>&1 |
    grep -i -E "${pattern}" > "${OUT_DIR}/${name}.txt" || true
}

RELEVANT_LOG_PATTERN='WG_|WatchGuard|watch_guard|Health Connect|healthconnect|WG_HC|WG_RUNTIME|WG_BOOT|WG_GPS|WG_UPLOAD|health|heart|pulse|bpm|steps|spo2|oxygen|zepp|huami|amazfit|haylou|fitcloud|xiaomi|mi fitness|location|gps|fused|foreground service|ForegroundService|ServiceStartNotAllowed|SecurityException|ActivityManager|JobScheduler|AlarmManager'
COMPANION_PATTERN='zepp|huami|amazfit|haylou|fitcloud|yingsheng|xiaomi|wearable|mi fitness|health|watch|fitness'
COMPANION_PACKAGES=(
  "com.huami.watch.hmwatchmanager"
  "com.xiaomi.wearable"
  "com.yingsheng.hayloufun"
  "com.google.android.apps.healthdata"
  "com.google.android.healthconnect.controller"
)

build_logcat_time_args "${SINCE}"

{
  echo "captured_at_utc=$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "captured_at_local=$(date +"%Y-%m-%dT%H:%M:%S%z")"
  echo "serial=${SERIAL}"
  echo "package=${PACKAGE}"
  echo "adb=$("${ADB_BIN}" version | head -n 1)"
  echo "out_dir=${OUT_DIR}"
  echo "since=${SINCE}"
  echo "resolved_logcat_time=${RESOLVED_LOGCAT_TIME}"
  echo "live_seconds=${LIVE_SECONDS}"
  echo "full_logcat=${FULL_LOGCAT}"
  echo "screenshot=${SCREENSHOT}"
  echo
  echo "privacy=raw capture may contain personal data, package state, logs, coordinates, tokens, local ids or screenshots. Keep it under docs/devices/captures and do not commit raw files."
} > "${OUT_DIR}/capture_meta.txt"

run_host_to_file "adb_devices" "${ADB_BIN}" devices -l

run_shell_to_file "device_identity" '
echo "[identity]"
echo manufacturer=$(getprop ro.product.manufacturer)
echo brand=$(getprop ro.product.brand)
echo model=$(getprop ro.product.model)
echo device=$(getprop ro.product.device)
echo product=$(getprop ro.product.name)
echo android_release=$(getprop ro.build.version.release)
echo sdk=$(getprop ro.build.version.sdk)
echo build=$(getprop ro.build.display.id)
echo fingerprint=$(getprop ro.build.fingerprint)
echo miui=$(getprop ro.miui.ui.version.name)
echo hyperos=$(getprop ro.mi.os.version.name)
echo
echo "[time]"
date
settings get global auto_time || true
settings get global auto_time_zone || true
settings get global time_zone || true
echo
echo "[names]"
settings get secure bluetooth_name || true
settings get global device_name || true
settings get secure bluetooth_address || true
'

run_shell_to_file "device_runtime_state" '
echo "[uptime]"
cat /proc/uptime || true
echo
echo "[battery]"
dumpsys battery || true
echo
echo "[power]"
dumpsys power | sed -n "1,220p" || true
'

run_shell_to_file "relevant_packages" "
pm list packages -f | grep -i -E '${COMPANION_PATTERN}' | sort || true
"

run_shell_to_file "watch_guard_package" "dumpsys package ${PACKAGE} || true"
run_shell_to_file "watch_guard_permissions" "
echo '[package permissions]'
dumpsys package ${PACKAGE} | grep -n -i -E 'versionName|versionCode|targetSdk|minSdk|granted=.*(true|false)|android.permission.(ACCESS_FINE_LOCATION|ACCESS_COARSE_LOCATION|ACCESS_BACKGROUND_LOCATION|FOREGROUND_SERVICE|FOREGROUND_SERVICE_LOCATION|POST_NOTIFICATIONS|BODY_SENSORS|BLUETOOTH_SCAN|BLUETOOTH_CONNECT)|android.permission.health|Health|health' || true
echo
echo '[appops]'
appops get ${PACKAGE} || true
"

run_shell_to_file "watch_guard_process_and_storage" "
echo '[pid]'
pidof ${PACKAGE} || true
echo
echo '[activity package]'
dumpsys activity package ${PACKAGE} || true
echo
echo '[run-as tree: no file contents]'
run-as ${PACKAGE} sh -c 'pwd; find . -maxdepth 3 -type f -o -type d | sort | sed -n \"1,300p\"' || true
echo
echo '[run-as sizes: no file contents]'
run-as ${PACKAGE} sh -c 'du -ah . 2>/dev/null | sort -h | tail -n 120' || true
"

run_shell_to_file "health_connect_state" '
echo "[providers]"
pm list packages -f | grep -i -E "healthdata|healthconnect|health.connect|google.android.health" || true
echo
echo "[healthdata package]"
dumpsys package com.google.android.apps.healthdata | grep -n -i -E "Package \\[|versionName|versionCode|targetSdk|minSdk|enabled=|stopped=|hidden=|suspended=|installer|android.permission.health|Health|health" || true
echo
echo "[controller package]"
dumpsys package com.google.android.healthconnect.controller | grep -n -i -E "Package \\[|versionName|versionCode|targetSdk|minSdk|enabled=|stopped=|hidden=|suspended=|installer|android.permission.health|Health|health" || true
echo
echo "[entry points]"
cmd package resolve-activity --brief -a androidx.health.ACTION_HEALTH_CONNECT_SETTINGS || true
cmd package resolve-activity --brief -a android.health.connect.action.HEALTH_HOME_SETTINGS || true
cmd package resolve-activity --brief -a android.health.connect.action.MANAGE_HEALTH_PERMISSIONS || true
cmd package resolve-activity --brief -a androidx.health.ACTION_REQUEST_PERMISSIONS || true
'

run_shell_to_file "location_state" "
echo '[settings]'
settings get secure location_mode || true
cmd location is-location-enabled || true
echo
echo '[providers]'
cmd location providers || true
echo
echo '[appops]'
appops get ${PACKAGE} ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION ACCESS_BACKGROUND_LOCATION || true
echo
echo '[dumpsys location]'
dumpsys location || true
"

run_shell_to_file "bluetooth_state" '
echo "[manager]"
dumpsys bluetooth_manager || true
echo
echo "[adapter]"
dumpsys bluetooth_manager | grep -n -i -E "enabled|state|name|address|bond|connected|gatt|client|server|zepp|huami|amazfit|haylou|xiaomi|watch" || true
'

run_shell_to_file "sensors_jobs_alarms" "
echo '[sensorservice]'
dumpsys sensorservice || true
echo
echo '[jobs package]'
dumpsys jobscheduler | grep -n -i -E '${PACKAGE}|health|location|gps|watch|upload|zepp|huami|amazfit|haylou|xiaomi' -C 4 || true
echo
echo '[alarms package]'
dumpsys alarm | grep -n -i -E '${PACKAGE}|health|location|gps|watch|upload|zepp|huami|amazfit|haylou|xiaomi' -C 4 || true
"

for companion in "${COMPANION_PACKAGES[@]}"; do
  safe_name="$(printf '%s' "${companion}" | tr -c '[:alnum:]_.-' '_')"
  run_shell_to_file "package_${safe_name}" "
if pm path ${companion} >/dev/null 2>&1; then
  echo '[path]'
  pm path ${companion} || true
  echo
  echo '[package]'
  dumpsys package ${companion} || true
  echo
  echo '[appops]'
  appops get ${companion} || true
  echo
  echo '[process]'
  pidof ${companion} || true
  dumpsys activity package ${companion} || true
else
  echo '${companion} not installed'
fi
"
done

run_logcat_filtered "logcat_relevant_recent" "${RELEVANT_LOG_PATTERN}"
run_logcat_filtered "logcat_watch_guard_recent" "WG_|WatchGuard|watch_guard|${PACKAGE}|Health Connect|WG_HC|WG_RUNTIME|WG_BOOT|WG_GPS|WG_UPLOAD|gps|location|health|heart|pulse|steps|upload|runtime"
run_logcat_filtered "logcat_companion_recent" "zepp|huami|amazfit|haylou|fitcloud|yingsheng|xiaomi|wearable|mi fitness|healthconnect|Health Connect|heart|pulse|steps|spo2|bluetoothgatt|gatt"

if [[ "${FULL_LOGCAT}" == "1" ]]; then
  echo "==> logcat_full_recent"
  "${ADB_DEVICE[@]}" logcat -d -v threadtime "${LOGCAT_TIME_ARGS[@]}" > "${OUT_DIR}/logcat_full_recent.txt" 2>&1 || true
fi

if [[ "${LIVE_SECONDS}" =~ ^[0-9]+$ ]] && [[ "${LIVE_SECONDS}" -gt 0 ]]; then
  if [[ "${CLEAR_LOGCAT}" == "1" ]]; then
    "${ADB_DEVICE[@]}" logcat -c || true
  fi
  echo "==> logcat_relevant_live_${LIVE_SECONDS}s"
  (
    "${ADB_DEVICE[@]}" logcat -v threadtime 2>&1 |
      grep --line-buffered -i -E "${RELEVANT_LOG_PATTERN}" \
        > "${OUT_DIR}/logcat_relevant_live_${LIVE_SECONDS}s.txt"
  ) &
  logcat_pid=$!
  sleep "${LIVE_SECONDS}"
  kill "${logcat_pid}" >/dev/null 2>&1 || true
  wait "${logcat_pid}" >/dev/null 2>&1 || true
fi

if [[ "${SCREENSHOT}" == "1" ]]; then
  echo "==> current_screen.png"
  remote_screen="/sdcard/watch_guard_capture_${STAMP}.png"
  "${ADB_DEVICE[@]}" shell screencap -p "${remote_screen}" >/dev/null 2>&1 || true
  "${ADB_DEVICE[@]}" pull "${remote_screen}" "${OUT_DIR}/current_screen.png" >/dev/null 2>&1 || true
  "${ADB_DEVICE[@]}" shell rm -f "${remote_screen}" >/dev/null 2>&1 || true
fi

{
  echo "# Device Capture"
  echo
  echo "- captured_at_utc: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "- serial: ${SERIAL}"
  echo "- package: ${PACKAGE}"
  echo "- since: ${SINCE}"
  echo
  echo "## Key Files"
  echo
  echo "- capture_meta.txt"
  echo "- device_identity.txt"
  echo "- watch_guard_permissions.txt"
  echo "- health_connect_state.txt"
  echo "- location_state.txt"
  echo "- bluetooth_state.txt"
  echo "- sensors_jobs_alarms.txt"
  echo "- logcat_relevant_recent.txt"
  echo "- logcat_watch_guard_recent.txt"
  echo "- logcat_companion_recent.txt"
  if [[ "${FULL_LOGCAT}" == "1" ]]; then
    echo "- logcat_full_recent.txt"
  fi
  if [[ "${LIVE_SECONDS}" =~ ^[0-9]+$ ]] && [[ "${LIVE_SECONDS}" -gt 0 ]]; then
    echo "- logcat_relevant_live_${LIVE_SECONDS}s.txt"
  fi
  if [[ "${SCREENSHOT}" == "1" ]]; then
    echo "- current_screen.png"
  fi
  echo
  echo "## Privacy"
  echo
  echo "Raw capture can contain personal data, package state, coordinates, local ids, tokens or screenshots. Keep under docs/devices/captures and do not commit raw files."
} > "${OUT_DIR}/README.md"

echo
echo "Done. Output: ${OUT_DIR}"
