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
  OUT_DIR="./docs/devices/captures/${SERIAL}"
fi

INTERNAL_DIR="${OUT_DIR}/pulled/internal"
ROOT_DIR="/data/user/0/${PACKAGE}"

mkdir -p "${INTERNAL_DIR}"

ADB=(adb -s "${SERIAL}")

decode_base64_file() {
  local input="$1"
  local output="$2"

  if base64 -d < "${input}" > "${output}" 2>/dev/null; then
    return 0
  fi

  if base64 -D -i "${input}" -o "${output}" 2>/dev/null; then
    return 0
  fi

  openssl base64 -d -A -in "${input}" -out "${output}"
}

pull_text() {
  local remote="$1"
  local output="$2"
  "${ADB[@]}" exec-out su -c "cat '${remote}'" > "${output}"
}

pull_binary() {
  local remote="$1"
  local output="$2"
  local encoded="${output}.b64"

  "${ADB[@]}" exec-out su -c "base64 '${remote}'" > "${encoded}"
  decode_base64_file "${encoded}" "${output}"
  rm -f "${encoded}"
}

if ! "${ADB[@]}" shell su -c id >/dev/null 2>&1; then
  echo "Root via su is required for ${PACKAGE}" >&2
  exit 1
fi

DB_REMOTE="$("${ADB[@]}" shell su -c "find '${ROOT_DIR}/databases' -maxdepth 1 -type f -name 'haylou_db_*' ! -name '*-wal' ! -name '*-shm' | head -n 1" | tr -d '\r')"
if [[ -z "${DB_REMOTE}" ]]; then
  echo "Unable to find haylou_db_* under ${ROOT_DIR}/databases" >&2
  exit 1
fi

echo "==> root_identity"
"${ADB[@]}" shell su -c 'id; getenforce 2>/dev/null || true' > "${OUT_DIR}/root_identity.txt"

echo "==> internal_manifest"
"${ADB[@]}" shell su -c "find '${ROOT_DIR}' -maxdepth 3 -type f 2>/dev/null | sort" > "${OUT_DIR}/internal_manifest.txt"

echo "==> internal_sizes"
"${ADB[@]}" shell su -c "ls -lh '${ROOT_DIR}/databases' '${ROOT_DIR}/shared_prefs' '${ROOT_DIR}/files/mmkv' 2>/dev/null" > "${OUT_DIR}/internal_sizes.txt"

echo "==> shared_prefs"
pull_text "${ROOT_DIR}/shared_prefs/haylou_sp_common.xml" "${INTERNAL_DIR}/haylou_sp_common.xml"
pull_text "${ROOT_DIR}/shared_prefs/haylou_protocol.xml" "${INTERNAL_DIR}/haylou_protocol.xml"
pull_text "${ROOT_DIR}/shared_prefs/com.yingsheng.hayloufun_preferences.xml" "${INTERNAL_DIR}/haylou_preferences.xml"
pull_text "${ROOT_DIR}/shared_prefs/token.xml" "${INTERNAL_DIR}/token.xml"

echo "==> sqlite"
pull_binary "${DB_REMOTE}" "${INTERNAL_DIR}/haylou_db.sqlite"
pull_binary "${DB_REMOTE}-wal" "${INTERNAL_DIR}/haylou_db.sqlite-wal"
pull_binary "${DB_REMOTE}-shm" "${INTERNAL_DIR}/haylou_db.sqlite-shm"
pull_binary "${ROOT_DIR}/databases/ue3.db" "${INTERNAL_DIR}/ue3.db"

echo "==> mmkv"
pull_binary "${ROOT_DIR}/files/mmkv/mmkv.default" "${INTERNAL_DIR}/mmkv.default"
strings "${INTERNAL_DIR}/mmkv.default" > "${INTERNAL_DIR}/mmkv.default.strings.txt" || true

echo "Done. Output: ${OUT_DIR}"
