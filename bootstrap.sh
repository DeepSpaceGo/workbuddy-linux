#!/usr/bin/env bash
#
# One-command build: resolves the latest official Windows installer from the
# WorkBuddy update API, verifies its SHA-256, downloads it, and runs build.sh.
#
# Usage: ./bootstrap.sh
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
API="https://www.workbuddy.ai/v2/update?platform=workbuddy-win32-x64-user&version=0.0.1"
CACHE="$ROOT/.cache"

command -v curl >/dev/null 2>&1 || { echo "error: curl is required" >&2; exit 1; }
mkdir -p "$CACHE"

echo "==> Resolving latest official Windows installer"
json="$(curl -fsSL "$API")" || { echo "error: update API request failed" >&2; exit 1; }

url="$(printf '%s' "$json" | sed -n 's/.*"url":"\([^"]*\)".*/\1/p')"
ver="$(printf '%s' "$json" | sed -n 's/.*"productVersion":"\([^"]*\)".*/\1/p')"
sha="$(printf '%s' "$json" | sed -n 's/.*"sha256hash":"\([^"]*\)".*/\1/p')"

if [[ -z "$url" ]]; then
  echo "error: could not resolve the installer URL (API response: $json)" >&2
  exit 1
fi

echo "    version: ${ver:-unknown}"
echo "    url:     $url"

dest="$CACHE/WorkBuddy-win32-x64-user-${ver:-latest}.exe"

if [[ -f "$dest" && -n "$sha" ]]; then
  if echo "$sha  $dest" | sha256sum -c - >/dev/null 2>&1; then
    echo "==> Using cached installer ($dest)"
  else
    echo "==> Cached installer is corrupt, re-downloading"
    rm -f "$dest"
  fi
fi

if [[ ! -f "$dest" ]]; then
  echo "==> Downloading installer (~512 MB)"
  curl -fL --retry 3 -o "$dest.part" "$url"
  if [[ -n "$sha" ]]; then
    echo "==> Verifying SHA-256"
    echo "$sha  $dest.part" | sha256sum -c -
  fi
  mv "$dest.part" "$dest"
fi

exec "$ROOT/build.sh" "$dest"
