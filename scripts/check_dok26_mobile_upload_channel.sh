#!/usr/bin/env bash

set -euo pipefail

API_BASE="${API_BASE:-https://api.dok26.z4m.online/api}"
DEVICE_KEY="${DEVICE_KEY:-}"
TIMEOUT_SECONDS="${TIMEOUT_SECONDS:-15}"
FULL_WRITE=false

usage() {
  cat <<'EOF'
Usage:
  bash scripts/check_dok26_mobile_upload_channel.sh [options]

Safe auth/channel probe, no database writes:
  bash scripts/check_dok26_mobile_upload_channel.sh

Full write probe: registers a diagnostic device and uploads test chunks:
  bash scripts/check_dok26_mobile_upload_channel.sh --full-write

Options:
  --api-base URL       API base URL. Default: https://api.dok26.z4m.online/api
  --device-key KEY     Optional per-device key for full-write mode.
  --full-write         Create diagnostic device + upload location/health/snapshot/log chunks.
  -h, --help           Show this help.

Environment aliases:
  API_BASE, DEVICE_KEY, TIMEOUT_SECONDS

Exit codes:
  0  channel/auth probe passed
  1  server/channel/upload failed

Notes:
  - Default mode intentionally sends an invalid register payload. A 400 response means
    the request reached business validation, so auth did not block the channel.
  - 401 in the auth probe usually means an old deployment-wide ingest gate is still
    running on the server.
  - --full-write creates real diagnostic rows in the server database.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --api-base)
      API_BASE="${2:-}"
      shift 2
      ;;
    --device-key)
      DEVICE_KEY="${2:-}"
      shift 2
      ;;
    --full-write)
      FULL_WRITE=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

API_BASE="${API_BASE%/}"

if [[ -z "$API_BASE" ]]; then
  echo "API base URL is empty" >&2
  exit 1
fi

if ! command -v curl >/dev/null 2>&1; then
  echo "curl is required" >&2
  exit 1
fi

if ! command -v node >/dev/null 2>&1; then
  echo "node is required for JSON parsing in --full-write mode" >&2
  exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

LAST_BODY="$TMP_DIR/response.body"
LAST_STATUS=""

request_json() {
  local method="$1"
  local path="$2"
  local body="${3:-}"
  local url="${API_BASE}${path}"
  local status
  local args=(
    -sS
    --max-time "$TIMEOUT_SECONDS"
    -o "$LAST_BODY"
    -w '%{http_code}'
    -X "$method"
    -H 'Content-Type: application/json'
  )

  if [[ -n "$body" ]]; then
    args+=(--data "$body")
  fi
  args+=("$url")

  status="$(curl "${args[@]}")"

  LAST_STATUS="$status"
}

print_body_preview() {
  node -e '
const fs = require("fs");
const path = process.argv[1];
const raw = fs.existsSync(path) ? fs.readFileSync(path, "utf8") : "";
if (!raw.trim()) process.exit(0);
try {
  const parsed = JSON.parse(raw);
  console.log(JSON.stringify(parsed, null, 2).slice(0, 1400));
} catch {
  console.log(raw.slice(0, 1400));
}
' "$LAST_BODY"
}

json_get() {
  local expression="$1"
  node -e "
const fs = require('fs');
const raw = fs.readFileSync(process.argv[1], 'utf8');
const data = JSON.parse(raw);
const value = (() => { return ${expression}; })();
if (value != null) process.stdout.write(String(value));
" "$LAST_BODY"
}

require_status_2xx() {
  local label="$1"
  if [[ "$LAST_STATUS" -lt 200 || "$LAST_STATUS" -ge 300 ]]; then
    echo "FAIL: $label returned HTTP $LAST_STATUS" >&2
    print_body_preview >&2
    exit 1
  fi
}

echo "API base: $API_BASE"
echo "Deployment-wide ingest key: disabled in current MVP server model"

echo
echo "1) Health readiness"
request_json GET "/health/ready"
echo "HTTP $LAST_STATUS"
print_body_preview
require_status_2xx "health readiness"

echo
echo "2) Auth gate probe"
request_json POST "/mobile/devices/register" "{}"
echo "HTTP $LAST_STATUS"
print_body_preview

case "$LAST_STATUS" in
  400)
    echo "PASS: auth did not block the request; server reached register validation."
    ;;
  401)
    echo "FAIL: auth blocked mobile upload. The server is likely still running an old deployment-wide ingest gate." >&2
    exit 1
    ;;
  503)
    echo "FAIL: server returned 503 during auth probe." >&2
    exit 1
    ;;
  *)
    if [[ "$LAST_STATUS" -ge 200 && "$LAST_STATUS" -lt 300 ]]; then
      echo "PASS: auth did not block the request."
    else
      echo "FAIL: unexpected auth probe status HTTP $LAST_STATUS" >&2
      exit 1
    fi
    ;;
esac

if [[ "$FULL_WRITE" != true ]]; then
  echo
  echo "Done: safe channel probe passed. Use --full-write to test actual register/upload."
  exit 0
fi

RUN_ID="diag-$(date -u +%Y%m%dT%H%M%SZ)-$RANDOM"
APP_INSTALL_ID="install-$RUN_ID"
STABLE_DEVICE_KEY="wgdev-$RUN_ID"
CLIENT_DEVICE_ID="client-$RUN_ID"
DEVICE_KEY="${DEVICE_KEY:-wgkey-$RUN_ID}"
NOW_ISO="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

echo
echo "3) Full write diagnostic"
echo "Run id: $RUN_ID"
echo "Device key: generated/provided (${#DEVICE_KEY} chars)"
echo "This will create diagnostic rows in the server database."

REGISTER_BODY="$(cat <<EOF
{
  "user": {
    "externalUserKey": "diagnostic:$RUN_ID",
    "displayName": "Diagnostic Upload Probe"
  },
  "device": {
    "stableDeviceKey": "$STABLE_DEVICE_KEY",
    "appInstallId": "$APP_INSTALL_ID",
    "clientDeviceId": "$CLIENT_DEVICE_ID",
    "deviceKind": "phone",
    "platform": "android",
    "label": "Diagnostic upload probe $RUN_ID",
    "capabilities": {
      "gps": true,
      "healthChunks": true,
      "locationChunks": true,
      "runtimeLogs": true,
      "diagnostic": true
    },
    "permissionState": {
      "diagnostic": true
    },
    "meta": {
      "source": "scripts/check_dok26_mobile_upload_channel.sh",
      "runId": "$RUN_ID"
    }
  },
  "deviceKey": "$DEVICE_KEY"
}
EOF
)"

request_json POST "/mobile/devices/register" "$REGISTER_BODY"
echo "register: HTTP $LAST_STATUS"
print_body_preview
require_status_2xx "device register"
DEVICE_ID="$(json_get "data.device && data.device.id")"
if [[ -z "$DEVICE_ID" ]]; then
  DEVICE_ID="$(json_get "data.device?.id || data.device_id || data.id")"
fi
if [[ -z "$DEVICE_ID" ]]; then
  DEVICE_ID="$(json_get "data.device && data.device.id")"
fi
if [[ -z "$DEVICE_ID" ]]; then
  DEVICE_ID="$(node -e '
const fs = require("fs");
const data = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
process.stdout.write(String(data.device?.id || ""));
' "$LAST_BODY")"
fi
if [[ -z "$DEVICE_ID" ]]; then
  echo "FAIL: register response did not include device.id" >&2
  exit 1
fi

LOCATION_BODY="$(cat <<EOF
{
  "deviceId": "$DEVICE_ID",
  "deviceKey": "$DEVICE_KEY",
  "chunkKey": "$RUN_ID-location",
  "sourceAdapterId": "diagnostic_gps",
  "points": [
    {
      "t": "$NOW_ISO",
      "lat": 55.7558,
      "lon": 37.6173,
      "acc": 12,
      "p": "diagnostic"
    }
  ]
}
EOF
)"
request_json POST "/mobile/location/chunks" "$LOCATION_BODY"
echo "location chunk: HTTP $LAST_STATUS"
print_body_preview
require_status_2xx "location chunk"

HEALTH_BODY="$(cat <<EOF
{
  "deviceId": "$DEVICE_ID",
  "deviceKey": "$DEVICE_KEY",
  "chunkKey": "$RUN_ID-health",
  "sourceAdapterId": "diagnostic_health",
  "samples": [
    {
      "t": "$NOW_ISO",
      "hr": 72,
      "spo2": 98,
      "steps": 1234,
      "battery": 88,
      "source": "diagnostic"
    }
  ]
}
EOF
)"
request_json POST "/mobile/health/chunks" "$HEALTH_BODY"
echo "health chunk: HTTP $LAST_STATUS"
print_body_preview
require_status_2xx "health chunk"

SNAPSHOT_BODY="$(cat <<EOF
{
  "deviceId": "$DEVICE_ID",
  "deviceKey": "$DEVICE_KEY",
  "snapshotKey": "$RUN_ID-snapshot",
  "recordedAt": "$NOW_ISO",
  "runtimeState": {
    "diagnostic": true,
    "runId": "$RUN_ID"
  },
  "permissionState": {
    "location": true,
    "healthConnect": true
  },
  "healthConnectState": {
    "diagnostic": true
  },
  "locationState": {
    "diagnostic": true
  },
  "appState": {
    "diagnostic": true
  }
}
EOF
)"
request_json POST "/mobile/snapshots" "$SNAPSHOT_BODY"
echo "snapshot: HTTP $LAST_STATUS"
print_body_preview
require_status_2xx "snapshot"

LOG_BODY="$(cat <<EOF
{
  "deviceId": "$DEVICE_ID",
  "deviceKey": "$DEVICE_KEY",
  "chunkKey": "$RUN_ID-runtime-log",
  "events": [
    {
      "t": "$NOW_ISO",
      "level": "info",
      "scope": "diagnostic",
      "message": "Diagnostic runtime log from upload channel probe",
      "context": {
        "runId": "$RUN_ID"
      }
    }
  ]
}
EOF
)"
request_json POST "/mobile/runtime/log-chunks" "$LOG_BODY"
echo "runtime log chunk: HTTP $LAST_STATUS"
print_body_preview
require_status_2xx "runtime log chunk"

request_json GET "/mobile/devices/$DEVICE_ID/bootstrap"
echo "bootstrap: HTTP $LAST_STATUS"
print_body_preview
require_status_2xx "bootstrap"

echo
echo "PASS: full write upload channel works for diagnostic device $DEVICE_ID"
echo "Run id: $RUN_ID"
