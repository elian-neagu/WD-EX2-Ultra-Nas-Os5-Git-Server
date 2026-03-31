#!/usr/bin/env sh
# Start Gitea on the NAS using GITEA_WORK_DIR. Run from SSH or cron @reboot.
#
# 1. Copy gitea binary next to this script or set GITEA_BIN.
# 2. Copy env.example to gitea.env, edit paths and ROOT_URL.
# 3. Run: sh gitea-start.sh
#
# Optional: nohup sh gitea-start.sh >> /path/to/gitea.log 2>&1 &

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_FILE="${GITEA_ENV:-${SCRIPT_DIR}/gitea.env}"

if [ ! -r "$ENV_FILE" ]; then
  echo "Missing $ENV_FILE — copy env.example and edit." >&2
  exit 1
fi
# shellcheck disable=SC1090
. "$ENV_FILE"

GITEA_BIN="${GITEA_BIN:-${SCRIPT_DIR}/gitea}"
export GITEA_WORK_DIR="${GITEA_WORK_DIR:?Set GITEA_WORK_DIR in gitea.env}"

if [ ! -x "$GITEA_BIN" ]; then
  echo "Gitea binary not executable: $GITEA_BIN" >&2
  exit 1
fi

mkdir -p "$GITEA_WORK_DIR"

if [ -n "${GITEA_CONFIG:-}" ]; then
  exec "$GITEA_BIN" web --config "$GITEA_CONFIG"
fi

exec "$GITEA_BIN" web
