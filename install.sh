#!/usr/bin/env bash
# Adds a desktop entry for the current user.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APPS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
mkdir -p "$APPS"
sed "s|@ROOT@|$DIR|g" "$DIR/workbuddy.desktop.in" > "$APPS/workbuddy.desktop"
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$APPS" >/dev/null 2>&1 || true
fi
echo "Installed desktop entry: $APPS/workbuddy.desktop"
