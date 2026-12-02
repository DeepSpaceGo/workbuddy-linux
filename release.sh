#!/usr/bin/env bash
#
# Packages the built app into a release archive for GitHub Releases.
# Run ./build.sh first.
#
# Usage: ./release.sh            # version defaults to 5.11.7
#        VERSION=5.11.7 ./release.sh
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="${VERSION:-5.11.7}"

if [[ ! -x "$ROOT/dist/workbuddy" ]]; then
  echo "error: dist/workbuddy not found. Run ./build.sh first." >&2
  exit 1
fi

cd "$ROOT"

FILES=(README.md LICENSE run.sh install.sh workbuddy.desktop.in dist)

if command -v zstd >/dev/null 2>&1; then
  OUT="workbuddy-linux-${VERSION}-x86_64.tar.zst"
  echo "==> Packaging $OUT (zstd)"
  tar -cf - "${FILES[@]}" | zstd -12 -T0 -f -o "$OUT"
else
  OUT="workbuddy-linux-${VERSION}-x86_64.tar.xz"
  echo "==> Packaging $OUT (xz; install zstd for faster compression)"
  tar -cJf "$OUT" "${FILES[@]}"
fi

sha256sum "$OUT" > "$OUT.sha256"

echo
echo "Created: $OUT ($(du -h "$OUT" | cut -f1))"
echo "Checksum: $OUT.sha256"
echo
cat <<EOF
Upload to GitHub Releases:

    gh release create v${VERSION} "$OUT" "$OUT.sha256" \\
      --title "WorkBuddy ${VERSION} for Linux" \\
      --notes "Unofficial Linux build. See README for details."

Or attach both files manually on the GitHub Releases page.

Users install with:

    tar -xf $OUT
    ./run.sh

NOTE: this archive contains Tencent's WorkBuddy binaries. Publishing it may
violate the upstream license. Decide at your own discretion.
EOF
