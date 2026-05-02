#!/bin/zsh

set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")" && pwd)"
FLUTTER_BIN="${FLUTTER_BIN:-/Users/trbrmrdr/Library/Flutter/bin/flutter}"
KEYTOOL_BIN="${KEYTOOL_BIN:-/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool}"
PROPERTIES_FILE="$PROJECT_ROOT/android-release.properties"
KEYSTORE_FILE="$PROJECT_ROOT/android-release.keystore"
OUTPUT_DIR="$PROJECT_ROOT/dist"
OUTPUT_APK="$OUTPUT_DIR/watch_guard-release.apk"
CLEAN_BUILD=0

for arg in "$@"; do
  case "$arg" in
    --clean)
      CLEAN_BUILD=1
      ;;
    *)
      echo "Unknown option: $arg" >&2
      echo "Usage: ./build_release_apk.sh [--clean]" >&2
      exit 1
      ;;
  esac
done

if [[ ! -x "$FLUTTER_BIN" ]]; then
  echo "Flutter binary not found: $FLUTTER_BIN" >&2
  exit 1
fi

if [[ ! -x "$KEYTOOL_BIN" ]]; then
  if command -v keytool >/dev/null 2>&1; then
    KEYTOOL_BIN="$(command -v keytool)"
  else
    echo "keytool not found. Install JDK or Android Studio JBR." >&2
    exit 1
  fi
fi

random_secret() {
  openssl rand -hex 16
}

read_property() {
  local key="$1"
  grep -E "^${key}=" "$PROPERTIES_FILE" | head -n 1 | cut -d'=' -f2-
}

ensure_release_properties() {
  if [[ -f "$PROPERTIES_FILE" ]]; then
    return
  fi

  local store_password
  local key_password
  store_password="$(random_secret)"
  key_password="$(random_secret)"

  cat >"$PROPERTIES_FILE" <<EOF
storeFile=$(basename "$KEYSTORE_FILE")
storePassword=$store_password
keyAlias=watchguardrelease
keyPassword=$key_password
EOF

  chmod 600 "$PROPERTIES_FILE"
  echo "Created signing properties: $PROPERTIES_FILE"
}

ensure_keystore() {
  if [[ -f "$KEYSTORE_FILE" ]]; then
    return
  fi

  local store_password
  local key_password
  local key_alias

  store_password="$(read_property storePassword)"
  key_password="$(read_property keyPassword)"
  key_alias="$(read_property keyAlias)"

  "$KEYTOOL_BIN" -genkeypair \
    -storetype JKS \
    -keystore "$KEYSTORE_FILE" \
    -storepass "$store_password" \
    -keypass "$key_password" \
    -alias "$key_alias" \
    -keyalg RSA \
    -keysize 4096 \
    -validity 10000 \
    -dname "CN=Watch Guard Release, OU=Spi.Ski, O=Spi.Ski, L=Moscow, S=Moscow, C=RU"

  chmod 600 "$KEYSTORE_FILE"
  echo "Created release keystore: $KEYSTORE_FILE"
}

build_release_apk() {
  mkdir -p "$OUTPUT_DIR"
  cd "$PROJECT_ROOT"

  if [[ "$CLEAN_BUILD" -eq 1 ]]; then
    "$FLUTTER_BIN" clean
  fi
  "$FLUTTER_BIN" pub get
  "$FLUTTER_BIN" build apk --release --no-tree-shake-icons

  cp "$PROJECT_ROOT/build/app/outputs/flutter-apk/app-release.apk" "$OUTPUT_APK"
  echo "Release APK ready: $OUTPUT_APK"
}

ensure_release_properties
ensure_keystore
build_release_apk
