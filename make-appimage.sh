#!/usr/bin/env bash
#
# Packages the built app into a single-file AppImage.
# Run ./build.sh first.
#
# Usage: ./make-appimage.sh
#        VERSION=5.11.7 ./make-appimage.sh
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="${VERSION:-5.11.7}"
ARCH="x86_64"
DIST="$ROOT/dist"
WORK="$ROOT/.appimage"
APPDIR="$WORK/AppDir"

if [[ ! -x "$DIST/workbuddy" ]]; then
  echo "error: dist/workbuddy not found. Run ./build.sh first." >&2
  exit 1
fi

rm -rf "$WORK"
mkdir -p \
  "$APPDIR/usr/lib/workbuddy" \
  "$APPDIR/usr/share/applications" \
  "$APPDIR/usr/share/icons/hicolor/256x256/apps"

echo "==> Staging AppDir"
# Hardlink when possible to avoid duplicating ~1.7 GB.
cp -al "$DIST/." "$APPDIR/usr/lib/workbuddy/" 2>/dev/null \
  || cp -a "$DIST/." "$APPDIR/usr/lib/workbuddy/"

cat > "$APPDIR/AppRun" <<'EOF'
#!/bin/sh
HERE="$(dirname "$(readlink -f "$0")")"
exec "$HERE/usr/lib/workbuddy/workbuddy" --no-sandbox "$@"
EOF
chmod +x "$APPDIR/AppRun"

cat > "$APPDIR/workbuddy.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=WorkBuddy
Comment=WorkBuddy AI Agent Desktop Application (unofficial Linux build)
Exec=workbuddy
Icon=workbuddy
Terminal=false
Categories=Development;Utility;
EOF
cp "$APPDIR/workbuddy.desktop" "$APPDIR/usr/share/applications/workbuddy.desktop"

ICON="$DIST/resources/app.asar.unpacked/resources/icon.png"
cp "$ICON" "$APPDIR/workbuddy.png"
cp "$ICON" "$APPDIR/usr/share/icons/hicolor/256x256/apps/workbuddy.png"

echo "==> Fetching appimagetool"
TOOL="$WORK/appimagetool"
curl -fL --retry 3 -o "$TOOL" \
  "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage"
chmod +x "$TOOL"

OUT="$ROOT/WorkBuddy-${VERSION}-${ARCH}.AppImage"
rm -f "$OUT"

echo "==> Building AppImage"
ARCH="$ARCH" APPIMAGE_EXTRACT_AND_RUN=1 "$TOOL" "$APPDIR" "$OUT"
chmod +x "$OUT"
sha256sum "$OUT" > "$OUT.sha256"

echo
echo "Created: $OUT ($(du -h "$OUT" | cut -f1))"
echo "Checksum: $OUT.sha256"
echo
cat <<EOF
Run it:

    chmod +x $(basename "$OUT")
    ./$(basename "$OUT")

The AppImage passes --no-sandbox to Chromium. If FUSE is unavailable, use:

    ./$(basename "$OUT") --appimage-extract-and-run

NOTE: the AppImage contains Tencent's WorkBuddy binaries. Publishing it may
violate the upstream license.
EOF
