#!/bin/bash
# usage: fix-wine.sh [--undo]
# Puts our build of Wine's ntdll.so in app-live, our copy of MetalSharp-Wine 17.0: returning to emulated code no longer
# needs a signal, which is slow on macOS. The source change is wine/*.patch, proposed as metalsharp/MetalSharp-Wine#371.
# Another version of MetalSharp-Wine is left alone.
set -eu
K="$(cd "$(dirname "$0")/.." && pwd)"
M="$HOME/wine-patch/ms17"; F=MetalSharp-Wine.app/Contents/lib/wine/aarch64-unix/ntdll.so
SRC="$M/app/$F"; DST="$M/app-live/$F"; FIXED="$K/wine/bin/ntdll.so"; NEW="$DST.new"
ORIG=2b1c1105ab1298d0578897f1a1bd677095cb755d23f9570081553c10d8bc50b9
if pgrep -f 'RelicCardinal[.]exe|msbridge[.]exe' >/dev/null; then echo "AoE4 is running - quit it and re-run"; exit 1; fi
[ -f "$SRC" ] && [ -f "$DST" ] || { echo "MetalSharp-Wine 17.0 is not installed in $M"; exit 1; }
trap 'rm -f "$NEW"' EXIT
if [ "${1:-}" = --undo ]; then
  cp "$SRC" "$NEW"; mv "$NEW" "$DST"; echo "original ntdll.so restored"; exit
fi
echo "$ORIG  $SRC" | shasum -a 256 -c - >/dev/null 2>&1 || { echo "not MetalSharp-Wine 17.0's ntdll.so, left as it is"; exit 1; }
[ -f "$FIXED" ] || { echo "$FIXED is missing: run this from the folder of the download"; exit 1; }
cp "$FIXED" "$NEW"; xattr -d com.apple.quarantine "$NEW" 2>/dev/null || true
codesign -f -s - "$NEW" 2>/dev/null; codesign -v "$NEW"
mv "$NEW" "$DST"; echo "Wine's ntdll.so fixed (faster return to emulated code)"
