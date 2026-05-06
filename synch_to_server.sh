#!/bin/bash

set -euo pipefail

SERVER="${SERVER:-root@144.31.198.70}"
SSH_OPTS="${SSH_OPTS:- -o ServerAliveInterval=30 -o ServerAliveCountMax=20}"

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
DOCKER_SCRIPT="$ROOT_DIR/../synch_to_server.sh"
SERVER_SCRIPT="$ROOT_DIR/server/synch_to_server.sh"
ANDROID_SCRIPT="$ROOT_DIR/app/publish_android_apk.sh"

DO_BETA=false
DO_ANDROID=false
DO_SERVER=false
DO_ADMIN=false
DO_RELEASE_DEVICE=false

help() {
  cat <<EOF
Usage: bash ./synch_to_server.sh -web|-beta|-android|-rd|-server|-admin|-all

  -web      sync static web install landing with existing APK metadata -> https://dok26.z4m.online
  -beta     refresh Android APK download + sync static web install landing -> https://dok26.z4m.online
  -app      alias for -beta
  -android  build, publish and upload Android APK -> https://dok26.z4m.online/downloads
  -rd       install existing Android release APK to a connected device; runs -beta first only when no APK exists
  -server   build and sync API -> https://api.dok26.z4m.online
  -admin    build and sync admin -> https://admin.dok26.z4m.online
  -all      beta + android + server + admin

Docker/Caddy:
  bash ../synch_to_server.sh --dok26
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -web) DO_BETA=true ;;
    -beta|-app) DO_BETA=true; DO_ANDROID=true ;;
    -android) DO_ANDROID=true ;;
    -rd) DO_RELEASE_DEVICE=true ;;
    -server) DO_SERVER=true ;;
    -admin) DO_ADMIN=true ;;
    -all) DO_BETA=true; DO_ANDROID=true; DO_SERVER=true; DO_ADMIN=true ;;
    -h|--help) help; exit 0 ;;
    *) echo "Unknown option: $1"; help; exit 1 ;;
  esac
  shift
done

if ! $DO_BETA && ! $DO_ANDROID && ! $DO_RELEASE_DEVICE && ! $DO_SERVER && ! $DO_ADMIN; then
  help
  exit 1
fi

install_release_device() {
  local status

  set +e
  bash "$ANDROID_SCRIPT" --install-existing
  status=$?
  set -e

  if [[ "$status" -eq 0 ]]; then
    return
  fi

  if [[ "$status" -ne 2 ]]; then
    exit "$status"
  fi

  echo "No local Android APK found in app/web/downloads; running -beta before device install."
  bash "$0" -beta
  bash "$ANDROID_SCRIPT" --install-existing
}

$DO_ANDROID && bash "$ANDROID_SCRIPT"
$DO_BETA && bash "$DOCKER_SCRIPT" --dok26
$DO_RELEASE_DEVICE && install_release_device
$DO_SERVER && bash "$SERVER_SCRIPT" -server
$DO_ADMIN && bash "$SERVER_SCRIPT" -admin

echo "Done"
