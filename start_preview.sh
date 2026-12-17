#!/usr/bin/env bash
# Single command that makes the WORLDSEED preview reachable.
#
#   bash start_preview.sh               ensure the supervised server is up on port 3000
#   bash start_preview.sh --foreground  run the supervisor in this terminal
#
# Idempotent and safe to run at any time from any directory. The first run
# starts a detached supervisor (preview_supervisor.sh) that runs dev_server.py,
# which downloads Godot when missing and rebuilds build/web only when it is
# missing or older than the game sources. Later runs reuse the running stack.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

export HOST="${HOST:-0.0.0.0}"
export PORT="${PORT:-3000}"
RUNTIME_DIR="${TMPDIR:-/tmp}"
LOCK_FILE="$RUNTIME_DIR/worldseed-preview-supervisor.lock"
LOG_FILE="${WORLDSEED_PREVIEW_LOG:-$RUNTIME_DIR/worldseed-preview.log}"
URL="http://127.0.0.1:$PORT"

if [ "${1:-}" = "--foreground" ]; then
  shift
  exec bash preview_supervisor.sh "$@"
fi

healthy() {
  curl -fsS --max-time 3 "$URL/healthz" >/dev/null 2>&1
}

supervisor_alive() {
  # The supervisor holds an exclusive flock on LOCK_FILE for its whole life.
  ! flock -n "$LOCK_FILE" true 2>/dev/null
}

if supervisor_alive; then
  echo "WORLDSEED preview supervisor is already running; waiting for $URL/healthz ..."
elif healthy; then
  echo "WORLDSEED preview already answers at $URL/ but no supervisor is running." >&2
  echo "Stop that server, then run this command again to enable auto-restart." >&2
  exit 0
else
  echo "Starting WORLDSEED preview supervisor (log: $LOG_FILE) ..."
  if command -v setsid >/dev/null 2>&1; then
    nohup setsid bash preview_supervisor.sh "$@" >>"$LOG_FILE" 2>&1 </dev/null &
  else
    nohup bash preview_supervisor.sh "$@" >>"$LOG_FILE" 2>&1 </dev/null &
  fi
fi

# The detached supervisor needs a moment to take its lock on a busy machine;
# do not treat a not-yet-alive supervisor as failure during the first seconds.
deadline=$((SECONDS + ${WORLDSEED_PREVIEW_TIMEOUT:-240}))
until healthy; do
  if [ "$SECONDS" -ge "$deadline" ] || { [ "$SECONDS" -ge 5 ] && ! supervisor_alive && ! healthy; }; then
    echo "WORLDSEED preview did not become healthy in time; last log lines:" >&2
    tail -n 20 "$LOG_FILE" >&2 || true
    exit 1
  fi
  sleep 0.5
done

echo "WORLDSEED preview is ready at $URL/ (health OK, log: $LOG_FILE)"
