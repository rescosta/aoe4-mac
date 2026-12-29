#!/bin/bash
# usage: fix-mullion.sh [--undo]
# Puts a newer Mullion (Direct3D on Metal) in app-live, our copy of MetalSharp-Wine 17.0. It has the change proposed as
# dttdrv/mullion#809: a copy of the smoothed picture that repeats the one before is skipped. Source: mullion/README.md.
# Its shader cache is a folder of its own, so the two versions never read each other's shaders.
set -eu
K="$(cd "$(dirname "$0")/.." && pwd)"
M="$HOME/wine-patch/ms17"; L=MetalSharp-Wine.app/Contents/lib/mullion; SRC="$M/app/$L"; DST="$M/app-live/$L"
PACK="$K/mullion/bin/mullion.tar.xz"; CACHE="$M/shader-cache"; E="$M/extra.env"
ORIG=fcaf6723b565edd10c36fa3460c0615eb1d903d363ff95670d8597d6f6fb5928
if pgrep -f 'RelicCardinal[.]exe|msbridge[.]exe' >/dev/null; then echo "AoE4 is running - quit it and re-run"; exit 1; fi
[ -d "$SRC" ] && [ -d "$DST" ] || { echo "MetalSharp-Wine 17.0 is not installed in $M"; exit 1; }
rm -rf "$DST.new" "$DST.old"; trap 'rm -rf "$DST.new"' EXIT
cp -c -R "$SRC" "$DST.new"
if [ "${1:-}" != --undo ]; then
  echo "$ORIG  $SRC/aarch64-windows/d3d12core.dll" | shasum -a 256 -c - >/dev/null 2>&1 || { echo "not MetalSharp-Wine 17.0's Mullion, left as it is"; exit 1; }
  [ -f "$PACK" ] || { echo "$PACK is missing: run this from the folder of the download"; exit 1; }
  tar -xf "$PACK" -C "$DST.new"
  so="$DST.new/aarch64-unix/winemetal.so"; xattr -d com.apple.quarantine "$so" 2>/dev/null || true
  codesign -f -s - "$so" 2>/dev/null; codesign -v "$so"
fi
mv "$DST" "$DST.old"; mv "$DST.new" "$DST"; rm -rf "$DST.old"
if [ "${1:-}" = --undo ]; then
  if [ -f "$E" ]; then grep -vxF "MULLION_SHADER_CACHE_PATH=\"$CACHE\"" "$E" > "$E.new" || true; mv "$E.new" "$E"; fi
  echo "original Mullion restored"
else
  mkdir -p "$CACHE"
  grep -q '^MULLION_SHADER_CACHE_PATH=' "$E" 2>/dev/null || printf '\nMULLION_SHADER_CACHE_PATH="%s"\n' "$CACHE" >> "$E"
  echo "Mullion updated"
fi
