#!/bin/bash

set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")" && pwd)"
BUILD_SCRIPT="$PROJECT_ROOT/build_release_apk.sh"
SOURCE_APK="$PROJECT_ROOT/dist/watch_guard-release.apk"
WEB_DOWNLOADS_DIR="$PROJECT_ROOT/web/downloads"
METADATA_FILE="$WEB_DOWNLOADS_DIR/android-apk.json"
PUBSPEC_FILE="$PROJECT_ROOT/pubspec.yaml"
LOCAL_PROPERTIES_FILE="$PROJECT_ROOT/android/local.properties"

SERVER="${SERVER:-root@144.31.198.70}"
SSH_OPTS="${SSH_OPTS:- -o ServerAliveInterval=30 -o ServerAliveCountMax=20}"
REMOTE_SITE_DIR="${REMOTE_SITE_DIR:-/srv/static/dok26.z4m.online}"
REMOTE_DOWNLOADS_DIR="$REMOTE_SITE_DIR/downloads"
BUILD_TZ="${BUILD_TZ:-Europe/Moscow}"
APPLICATION_ID="${APPLICATION_ID:-com.example.watch_guard_flutter}"
DOWNLOAD_BASE_URL="${DOWNLOAD_BASE_URL:-https://dok26.z4m.online/downloads}"
UPDATE_CHANNEL="${UPDATE_CHANNEL:-dev}"
MANDATORY_UPDATE="${MANDATORY_UPDATE:-false}"
RELEASE_NOTES="${RELEASE_NOTES:-Development Android APK build.}"

CLEAN_BUILD=0
SKIP_UPLOAD=0
VERSION_NAME=""
VERSION_CODE=""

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

write_property() {
  local file="$1"
  local key="$2"
  local value="$3"
  local tmp

  mkdir -p "$(dirname "$file")"
  touch "$file"
  tmp="$(mktemp)"
  if grep -qE "^${key}=" "$file"; then
    sed -E "s#^${key}=.*#${key}=${value}#" "$file" >"$tmp"
  else
    cp "$file" "$tmp"
    printf '%s=%s\n' "$key" "$value" >>"$tmp"
  fi
  mv "$tmp" "$file"
}

bump_app_version() {
  local raw_version
  local next_code

  raw_version="$(grep -E '^version:' "$PUBSPEC_FILE" | head -n 1 | awk '{print $2}')"
  if [[ -z "$raw_version" ]]; then
    echo "Cannot find pubspec version in $PUBSPEC_FILE" >&2
    exit 1
  fi

  VERSION_NAME="${raw_version%%+*}"
  if [[ "$raw_version" == *"+"* ]]; then
    VERSION_CODE="${raw_version##*+}"
  else
    VERSION_CODE="$(grep -E '^flutter.versionCode=' "$LOCAL_PROPERTIES_FILE" 2>/dev/null | head -n 1 | cut -d'=' -f2-)"
  fi
  if ! [[ "$VERSION_CODE" =~ ^[0-9]+$ ]]; then
    VERSION_CODE=1
  fi

  next_code=$((VERSION_CODE + 1))
  VERSION_CODE="$next_code"

  sed -i.bak -E "s#^version: .*#version: ${VERSION_NAME}+${VERSION_CODE}#" "$PUBSPEC_FILE"
  rm -f "$PUBSPEC_FILE.bak"
  write_property "$LOCAL_PROPERTIES_FILE" "flutter.versionName" "$VERSION_NAME"
  write_property "$LOCAL_PROPERTIES_FILE" "flutter.versionCode" "$VERSION_CODE"

  echo "Android app version bumped: ${VERSION_NAME}+${VERSION_CODE}"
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
  local download_url

  stamp="$(TZ="$BUILD_TZ" date '+%Y-%m-%d_%H-%M')"
  stamp_label="$(TZ="$BUILD_TZ" date '+%d.%m.%Y %H:%M %Z')"
  stamp_iso="$(TZ="$BUILD_TZ" date '+%Y-%m-%dT%H:%M:%S%z')"
  apk_name="watch_guard-android-${stamp}.apk"
  apk_path="$WEB_DOWNLOADS_DIR/$apk_name"
  download_url="${DOWNLOAD_BASE_URL%/}/$apk_name"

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
  "applicationId": "$APPLICATION_ID",
  "versionCode": $VERSION_CODE,
  "versionName": "$VERSION_NAME",
  "fileName": "$apk_name",
  "downloadPath": "/downloads/$apk_name",
  "downloadUrl": "$download_url",
  "builtAtIso": "$stamp_iso",
  "builtAtLabel": "$stamp_label",
  "sizeBytes": $size_bytes,
  "sha256": "$checksum",
  "channel": "$UPDATE_CHANNEL",
  "mandatory": $MANDATORY_UPDATE,
  "releaseNotes": "$RELEASE_NOTES"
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

bump_app_version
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
