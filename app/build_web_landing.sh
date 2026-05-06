#!/bin/bash

set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")" && pwd)"
WEB_SOURCE_DIR="$PROJECT_ROOT/web"
WEB_BUILD_DIR="$PROJECT_ROOT/build/web"

rm -rf "$WEB_BUILD_DIR"
mkdir -p "$WEB_BUILD_DIR"

copy_if_exists() {
  local source="$1"
  local target="$2"

  if [[ -e "$source" ]]; then
    mkdir -p "$(dirname "$target")"
    cp -R "$source" "$target"
  fi
}

copy_if_exists "$WEB_SOURCE_DIR/index.html" "$WEB_BUILD_DIR/index.html"
copy_if_exists "$WEB_SOURCE_DIR/manifest.json" "$WEB_BUILD_DIR/manifest.json"
copy_if_exists "$WEB_SOURCE_DIR/favicon.png" "$WEB_BUILD_DIR/favicon.png"
copy_if_exists "$WEB_SOURCE_DIR/icons" "$WEB_BUILD_DIR/icons"
copy_if_exists "$WEB_SOURCE_DIR/downloads" "$WEB_BUILD_DIR/downloads"

if [[ ! -f "$WEB_BUILD_DIR/downloads/android-apk.json" ]]; then
  echo "Missing APK metadata: $WEB_BUILD_DIR/downloads/android-apk.json" >&2
  echo "Run app/publish_android_apk.sh first or keep an existing metadata file in app/web/downloads/." >&2
  exit 1
fi

echo "Static web landing ready: $WEB_BUILD_DIR"
