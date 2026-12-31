#!/bin/bash
# usage: fix-mullion.sh [--undo]
# Puts our build of Mullion (Direct3D on Metal) in app-live, our copy of MetalSharp-Wine 18.0. Source: mullion/README.md.
# Another version of MetalSharp-Wine is left alone.
set -eu
K="$(cd "$(dirname "$0")/.." && pwd)"
M="$HOME/wine-patch/ms18"; L=MetalSharp-Wine.app/Contents/lib/mullion; SRC="$M/app/$L"; DST="$M/app-live/$L"
PACK="$K/mullion/bin/mullion.tar.xz"
ORIG=2b4e0496b1f8092ba74bc7d90189812a0763aac2d25efc061fb0d7da2a1aa71c
if pgrep -f 'msbridge[.]exe' >/dev/null; then echo "a game is running - quit it and re-run"; exit 1; fi
[ -d "$SRC" ] && [ -d "$DST" ] || { echo "MetalSharp-Wine 18.0 is not installed in $M"; exit 1; }
rm -rf "$DST.new" "$DST.old"; trap 'rm -rf "$DST.new"' EXIT
cp -c -R "$SRC" "$DST.new"
if [ "${1:-}" != --undo ]; then
  echo "$ORIG  $SRC/aarch64-windows/d3d12core.dll" | shasum -a 256 -c - >/dev/null 2>&1 || { echo "not MetalSharp-Wine 18.0's Mullion, left as it is"; exit 1; }
  [ -f "$PACK" ] || { echo "$PACK is missing: run this from the folder of the download"; exit 1; }
  tar -xf "$PACK" -C "$DST.new"
  grep mullion.tar.xz "$K/SHA256SUMS" > "$DST.new/bring-to-mac"   # the app compares it to know if this build is installed
  so="$DST.new/aarch64-unix/winemetal.so"; xattr -d com.apple.quarantine "$so" 2>/dev/null || true
  codesign -f -s - "$so" 2>/dev/null; codesign -v "$so"
fi
mv "$DST" "$DST.old"; mv "$DST.new" "$DST"; rm -rf "$DST.old"
if [ "${1:-}" = --undo ]; then echo "original Mullion restored"; else echo "Mullion updated"; fi
