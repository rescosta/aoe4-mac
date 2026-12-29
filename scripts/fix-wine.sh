#!/bin/bash
# usage: fix-wine.sh [--undo]
# Puts our builds of two Wine files in app-live, our copy of MetalSharp-Wine 17.0. The source changes are wine/*.patch.
#   ntdll.so    returning to emulated code no longer needs a signal, which is slow on macOS (MetalSharp-Wine#371)
#   wineserver  an idle timer no longer keeps the server and the game busy (Wine's own fix, MetalSharp-Wine#390)
# Another version of MetalSharp-Wine is left alone.
set -eu
K="$(cd "$(dirname "$0")/.." && pwd)"
M="$HOME/wine-patch/ms17"; C=MetalSharp-Wine.app/Contents; NEW=
if pgrep -f 'RelicCardinal[.]exe|msbridge[.]exe' >/dev/null; then echo "AoE4 is running - quit it and re-run"; exit 1; fi
trap '[ -z "$NEW" ] || rm -f "$NEW"' EXIT

fix() {   # <path in the app> <sha256 of MetalSharp 17.0's file>
  local src="$M/app/$C/$1" dst="$M/app-live/$C/$1" name fixed; name="$(basename "$1")"; fixed="$K/wine/bin/$name"
  [ -f "$src" ] && [ -f "$dst" ] || { echo "MetalSharp-Wine 17.0 is not installed in $M"; exit 1; }
  NEW="$dst.new"
  if [ "$undo" = 1 ]; then cp "$src" "$NEW"; mv "$NEW" "$dst"; echo "original $name restored"; return; fi
  echo "$2  $src" | shasum -a 256 -c - >/dev/null 2>&1 || { echo "not MetalSharp-Wine 17.0's $name, left as it is"; exit 1; }
  [ -f "$fixed" ] || { echo "$fixed is missing: run this from the folder of the download"; exit 1; }
  cp "$fixed" "$NEW"; chmod +x "$NEW"; xattr -d com.apple.quarantine "$NEW" 2>/dev/null || true
  codesign -f -s - "$NEW" 2>/dev/null; codesign -v "$NEW"
  mv "$NEW" "$dst"; echo "Wine's $name fixed"
}
undo=0; [ "${1:-}" != --undo ] || undo=1
fix lib/wine/aarch64-unix/ntdll.so 2b1c1105ab1298d0578897f1a1bd677095cb755d23f9570081553c10d8bc50b9
fix MacOS/wineserver 7bb29c31fafae80a324042c4b2860a334ce9a4261cbf26d3871659625bc06132
