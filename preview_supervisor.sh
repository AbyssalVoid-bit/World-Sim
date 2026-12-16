#!/usr/bin/env bash
# Auto-restarting supervisor for the WORLDSEED preview server.
#
# Runs in the foreground and keeps one dev_server.py child alive: when the
# child exits or is killed, it is started again after a short pause. Only one
# supervisor may run at a time (enforced with flock). Use start_preview.sh to
# launch it detached and wait for /healthz.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

RUNTIME_DIR="${TMPDIR:-/tmp}"
LOCK_FILE="$RUNTIME_DIR/worldseed-preview-supervisor.lock"
PID_FILE="$RUNTIME_DIR/worldseed-preview-supervisor.pid"

exec 9>"$LOCK_FILE"
if ! flock -n 9; then
  echo "[worldseed-supervisor] Another supervisor is already running; nothing to do." >&2
  exit 0
fi
echo "$$" > "$PID_FILE"

child=""
stop() {
  trap - EXIT INT TERM HUP
  if [ -n "$child" ] && kill -0 "$child" 2>/dev/null; then
    kill "$child" 2>/dev/null
    wait "$child" 2>/dev/null
  fi
  rm -f "$PID_FILE"
  exit 0
}
trap stop EXIT INT TERM HUP

echo "[worldseed-supervisor] $$ supervising the preview server" >&2
while true; do
  python3 dev_server.py "$@" &
  child=$!
  wait "$child"
  code=$?
  child=""
  echo "[worldseed-supervisor] dev_server.py exited with status $code; restarting in 1 s" >&2
  sleep 1 &
  wait $!
done
