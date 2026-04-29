#!/bin/bash

set -euo pipefail

SERVER="${SERVER:-root@144.31.198.70}"
SSH_OPTS="${SSH_OPTS:- -o ServerAliveInterval=30 -o ServerAliveCountMax=20}"

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
RUNTIME_DIR="$ROOT_DIR/runtime"
ADMIN_DIR="$ROOT_DIR/admin_panel"
DOCKER_SCRIPT="$ROOT_DIR/../../synch_to_server.sh"

REMOTE_SERVER_DIR="/opt/server.dok26.z4m.online"
REMOTE_ADMIN_DIR="/srv/static/admin.dok26.z4m.online"

SERVER_DOMAIN="https://api.dok26.z4m.online"
ADMIN_DOMAIN="https://admin.dok26.z4m.online"

DO_SERVER=false
DO_ADMIN=false

help() {
  cat <<EOF
Usage: bash ./server/synch_to_server.sh -server|-admin|-all

  -server   build and sync dok26 server -> ${SERVER_DOMAIN}
  -admin    build and sync dok26 admin -> ${ADMIN_DOMAIN}
  -all      server + admin

Host/Caddy runtime:
  bash ../../synch_to_server.sh --dok26-server --dok26-admin
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -server) DO_SERVER=true ;;
    -admin) DO_ADMIN=true ;;
    -all) DO_SERVER=true; DO_ADMIN=true ;;
    -h|--help) help; exit 0 ;;
    *) echo "Unknown option: $1"; help; exit 1 ;;
  esac
  shift
done

if ! $DO_SERVER && ! $DO_ADMIN; then
  help
  exit 1
fi

ensure_remote() {
  ssh $SSH_OPTS "$SERVER" "mkdir -p '$REMOTE_SERVER_DIR' '$REMOTE_ADMIN_DIR'"
}

sync_server() {
  echo "Build server -> ${SERVER_DOMAIN}"
  cd "$RUNTIME_DIR"
  npm run build
  ensure_remote
  rsync -rlptDz --progress \
    --no-owner \
    --no-group \
    --exclude '.git' \
    --exclude 'node_modules' \
    --exclude '.env' \
    --exclude '.DS_Store' \
    --exclude 'sources' \
    "$RUNTIME_DIR/" "$SERVER:$REMOTE_SERVER_DIR/"
  bash "$DOCKER_SCRIPT" --dok26-server
  echo "Server synced -> ${SERVER_DOMAIN}"
}

sync_admin() {
  echo "Build admin -> ${ADMIN_DOMAIN}"
  cd "$ADMIN_DIR"
  VITE_ADMIN_API_URL="${SERVER_DOMAIN}/admin-api" npm run build
  ensure_remote
  rsync -rlptDz --progress --no-owner --no-group "$ADMIN_DIR/dist/" "$SERVER:$REMOTE_ADMIN_DIR/"
  bash "$DOCKER_SCRIPT" --dok26-admin
  echo "Admin synced -> ${ADMIN_DOMAIN}"
}

$DO_SERVER && sync_server
$DO_ADMIN && sync_admin

echo "Done"
