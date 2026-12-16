#!/usr/bin/env bash
# Start the WORLDSEED preview server from any working directory.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
exec python3 dev_server.py "$@"
