#!/bin/bash

set -euo pipefail

SERVER="${SERVER:-root@144.31.198.70}"
SSH_OPTS="${SSH_OPTS:- -o ServerAliveInterval=30 -o ServerAliveCountMax=20}"

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
DOCKER_SCRIPT="$ROOT_DIR/../synch_to_server.sh"

DO_APP=false

help() {
  cat <<EOF
Usage: bash ./synch_to_server.sh -app|-all

  -app     build and sync flutter web -> https://dok26.z4m.online
  -all     same as -app

Docker/Caddy:
  bash ../synch_to_server.sh --dok26
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -app) DO_APP=true ;;
    -all) DO_APP=true ;;
    -h|--help) help; exit 0 ;;
    *) echo "Unknown option: $1"; help; exit 1 ;;
  esac
  shift
done

if ! $DO_APP; then
  help
  exit 1
fi

bash "$DOCKER_SCRIPT" --dok26

echo "Done"
