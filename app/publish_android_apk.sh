#!/bin/bash

set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")" && pwd)"
BUILD_SCRIPT="$PROJECT_ROOT/build_release_apk.sh"
SOURCE_APK="$PROJECT_ROOT/dist/watch_guard-release.apk"
WEB_DOWNLOADS_DIR="$PROJECT_ROOT/web/downloads"
METADATA_FILE="$WEB_DOWNLOADS_DIR/android-apk.json"

SERVER="${SERVER:-root@144.31.198.70}"
SSH_OPTS="${SSH_OPTS:- -o ServerAliveInterval=30 -o ServerAliveCountMax=20}"
REMOTE_SITE_DIR="${REMOTE_SITE_DIR:-/srv/static/dok26.z4m.online}"
REMOTE_DOWNLOADS_DIR="$REMOTE_SITE_DIR/downloads"
BUILD_TZ="${BUILD_TZ:-Europe/Moscow}"

CLEAN_BUILD=0
SKIP_UPLOAD=0

help() {
  cat <<EOF
Usage: bash ./app/publish_android_apk.sh [--clean] [--skip-upload]

Builds the latest Android release APK, stamps it with the build date,
replaces the previously published APK, updates web metadata and uploads
the new files to ${SERVER}:${REMOTE_DOWNLOADS_DIR}.

Options:
  --clean        run flutter clean before building release APK
  --skip-upload  only update local web/downloads metadata and APK
EOF
}

for arg in "$@"; do
  case "$arg" in
    --clean)
      CLEAN_BUILD=1
      ;;
    --skip-upload)
      SKIP_UPLOAD=1
      ;;
    -h|--help)
      help
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      help >&2
      exit 1
      ;;
  esac
done

file_size_bytes() {
  local target="$1"
  if stat -f%z "$target" >/dev/null 2>&1; then
    stat -f%z "$target"
  else
    stat -c%s "$target"
  fi
}

build_release() {
  if [[ ! -x "$BUILD_SCRIPT" ]]; then
    echo "Build script not found or not executable: $BUILD_SCRIPT" >&2
    exit 1
  fi

  if [[ "$CLEAN_BUILD" -eq 1 ]]; then
    bash "$BUILD_SCRIPT" --clean
  else
    bash "$BUILD_SCRIPT"
  fi
}

prepare_local_publish() {
  local stamp
  local stamp_label
  local stamp_iso
  local apk_name
  local apk_path
  local size_bytes
  local checksum

  stamp="$(TZ="$BUILD_TZ" date '+%Y-%m-%d_%H-%M')"
  stamp_label="$(TZ="$BUILD_TZ" date '+%d.%m.%Y %H:%M %Z')"
  stamp_iso="$(TZ="$BUILD_TZ" date '+%Y-%m-%dT%H:%M:%S%z')"
  apk_name="watch_guard-android-${stamp}.apk"
  apk_path="$WEB_DOWNLOADS_DIR/$apk_name"

  mkdir -p "$WEB_DOWNLOADS_DIR"
  rm -f "$WEB_DOWNLOADS_DIR"/watch_guard-android-*.apk
  rm -f "$WEB_DOWNLOADS_DIR"/watch_guard-android-*.apk.sha256

  cp "$SOURCE_APK" "$apk_path"
  size_bytes="$(file_size_bytes "$apk_path")"
  checksum="$(shasum -a 256 "$apk_path" | awk '{print $1}')"
  printf '%s  %s\n' "$checksum" "$apk_name" >"$apk_path.sha256"

  cat >"$METADATA_FILE" <<EOF
{
  "available": true,
  "fileName": "$apk_name",
  "downloadPath": "/downloads/$apk_name",
  "builtAtIso": "$stamp_iso",
  "builtAtLabel": "$stamp_label",
  "sizeBytes": $size_bytes,
  "sha256": "$checksum"
}
EOF

  echo "$apk_name"
}

upload_publish() {
  ssh $SSH_OPTS "$SERVER" "mkdir -p '$REMOTE_DOWNLOADS_DIR'"
  ssh $SSH_OPTS "$SERVER" "find '$REMOTE_DOWNLOADS_DIR' -maxdepth 1 -type f \\( -name 'watch_guard-android-*.apk' -o -name 'watch_guard-android-*.apk.sha256' \\) -delete"
  rsync -rlptDz --progress --no-owner --no-group \
    "$WEB_DOWNLOADS_DIR/" "$SERVER:$REMOTE_DOWNLOADS_DIR/"
}

build_release

if [[ ! -f "$SOURCE_APK" ]]; then
  echo "Built APK not found: $SOURCE_APK" >&2
  exit 1
fi

APK_NAME="$(prepare_local_publish)"

if [[ "$SKIP_UPLOAD" -eq 0 ]]; then
  upload_publish
fi

echo "Published Android APK: $APK_NAME"
echo "Local metadata: $METADATA_FILE"
if [[ "$SKIP_UPLOAD" -eq 0 ]]; then
  echo "Remote URL: https://dok26.z4m.online/downloads/$APK_NAME"
fi
