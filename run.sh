#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP="$DIR/dist/workbuddy"
if [[ ! -x "$APP" ]]; then
  echo "WorkBuddy is not built yet. Run ./build.sh first." >&2
  exit 1
fi
exec "$APP" --no-sandbox "$@"
