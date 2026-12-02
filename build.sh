#!/usr/bin/env bash
#
# Builds an unofficial Linux x86_64 port of the WorkBuddy desktop app
# from the official Windows installer.
#
# Usage:
#   ./build.sh /path/to/WorkBuddy-win32-x64-user-*.exe
#   ./build.sh            # auto-detects the installer in the repo root
#
set -euo pipefail

# --- pinned inputs ---------------------------------------------------------
ELECTRON_VERSION="37.10.3"
NODE_VERSION="22.22.2"
KOFFI_VERSION="2.16.2"
PYTHON_URL="https://github.com/astral-sh/python-build-standalone/releases/download/20260203/cpython-3.13.12+20260203-x86_64-unknown-linux-gnu-install_only.tar.gz"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="$ROOT/.build"
DIST="$ROOT/dist"

# --- helpers ---------------------------------------------------------------
die() { echo "error: $*" >&2; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || die "missing dependency: $1"; }
step() { echo; echo "==> $*"; }

need curl
need 7z
need unzip
need tar
need xz

INSTALLER="${1:-}"
if [[ -z "$INSTALLER" ]]; then
  INSTALLER="$(ls "$ROOT"/WorkBuddy-win32-x64-user-*.exe 2>/dev/null | head -n1 || true)"
fi
if [[ -z "$INSTALLER" || ! -f "$INSTALLER" ]]; then
  cat >&2 <<'EOF'
error: WorkBuddy Windows installer not found.

Download the Windows installer from the official WorkBuddy website, then run:

    ./build.sh /path/to/WorkBuddy-win32-x64-user-<version>-<hash>.exe

This project does not redistribute the installer or any Tencent binaries.
EOF
  exit 1
fi

echo "Installer: $INSTALLER"
echo "Output:    $DIST"

# --- 1. unpack the NSIS installer -----------------------------------------
step "[1/7] Extracting installer"
rm -rf "$WORK" "$DIST"
mkdir -p "$WORK/installer" "$WORK/app" "$DIST"
7z x "$INSTALLER" -o"$WORK/installer" -y >/dev/null
[[ -f "$WORK/installer/\$PLUGINSDIR/app-64.7z" ]] || die "app-64.7z not found inside the installer"
7z x "$WORK/installer/\$PLUGINSDIR/app-64.7z" -o"$WORK/app" -y >/dev/null

# --- 2. fetch the matching stock Electron runtime --------------------------
step "[2/7] Downloading Electron $ELECTRON_VERSION (linux-x64)"
curl -fL --retry 3 -o "$WORK/electron.zip" \
  "https://github.com/electron/electron/releases/download/v$ELECTRON_VERSION/electron-v$ELECTRON_VERSION-linux-x64.zip"
unzip -q "$WORK/electron.zip" -d "$DIST"

# --- 3. copy the application payload --------------------------------------
step "[3/7] Copying app.asar and unpacked native modules"
cp "$WORK/app/resources/app.asar" "$DIST/resources/app.asar"
cp -a "$WORK/app/resources/app.asar.unpacked" "$DIST/resources/app.asar.unpacked"

# --- 4. bundled Node runtime ----------------------------------------------
step "[4/7] Downloading Node $NODE_VERSION (linux-x64)"
mkdir -p "$DIST/resources/runtime/node"
curl -fL --retry 3 -o "$WORK/node.tar.xz" \
  "https://nodejs.org/dist/v$NODE_VERSION/node-v$NODE_VERSION-linux-x64.tar.xz"
tar -xJf "$WORK/node.tar.xz" -C "$DIST/resources/runtime/node" --strip-components=1

# --- 5. bundled Python runtime --------------------------------------------
step "[5/7] Downloading Python 3.13.12 (linux-x64)"
mkdir -p "$DIST/resources/runtime/python"
curl -fL --retry 3 -o "$WORK/python.tar.gz" "$PYTHON_URL"
tar -xzf "$WORK/python.tar.gz" -C "$DIST/resources/runtime/python" --strip-components=1

# --- 6. patch the app's JS so it runs on stock Electron -------------------
step "[6/7] Patching app.asar"
"$DIST/resources/runtime/node/bin/node" "$ROOT/scripts/patch-asar.mjs" "$DIST/resources/app.asar"

# --- 7. koffi Linux prebuild ----------------------------------------------
step "[7/7] Adding koffi Linux prebuild"
curl -fL --retry 3 -o "$WORK/koffi.tgz" \
  "https://registry.npmjs.org/koffi/-/koffi-$KOFFI_VERSION.tgz"
mkdir -p "$WORK/koffi"
tar -xzf "$WORK/koffi.tgz" -C "$WORK/koffi"
for d in \
  "$DIST/resources/app.asar.unpacked/node_modules/koffi" \
  "$DIST/resources/app.asar.unpacked/cli/node_modules/koffi"; do
  if [[ -d "$d" ]]; then
    mkdir -p "$d/build/koffi/linux_x64"
    cp "$WORK/koffi/package/build/koffi/linux_x64/koffi.node" "$d/build/koffi/linux_x64/koffi.node"
  fi
done

# --- finish ----------------------------------------------------------------
mv "$DIST/electron" "$DIST/workbuddy"
chmod +x "$DIST/workbuddy"

cat <<EOF

Build complete.

Run it with:

    ./run.sh

Optionally add a desktop entry:

    ./install.sh
EOF
