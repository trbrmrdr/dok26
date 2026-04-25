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

help() {
  cat <<EOF
Usage: bash ./synch_to_server.sh -beta|-android|-server|-admin|-all

  -beta     build and sync flutter web + refresh Android APK download -> https://dok26.z4m.online
  -app      alias for -beta
  -android  build, publish and upload Android APK -> https://dok26.z4m.online/downloads
  -server   build and sync API -> https://api.dok26.z4m.online
  -admin    build and sync admin -> https://admin.dok26.z4m.online
  -all      beta + android + server + admin

Docker/Caddy:
  bash ../synch_to_server.sh --dok26
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -beta|-app) DO_BETA=true; DO_ANDROID=true ;;
    -android) DO_ANDROID=true ;;
    -server) DO_SERVER=true ;;
    -admin) DO_ADMIN=true ;;
    -all) DO_BETA=true; DO_ANDROID=true; DO_SERVER=true; DO_ADMIN=true ;;
    -h|--help) help; exit 0 ;;
    *) echo "Unknown option: $1"; help; exit 1 ;;
  esac
  shift
done

if ! $DO_BETA && ! $DO_ANDROID && ! $DO_SERVER && ! $DO_ADMIN; then
  help
  exit 1
fi

$DO_ANDROID && bash "$ANDROID_SCRIPT"
$DO_BETA && bash "$DOCKER_SCRIPT" --dok26
$DO_SERVER && bash "$SERVER_SCRIPT" -server
$DO_ADMIN && bash "$SERVER_SCRIPT" -admin

echo "Done"
