#!/bin/bash
# usage: swap-fex.sh <fex-build.dll>   - install a FEX build for the Bridgeplay MetalSharp tool (app-live + prefix).
# Refuses while anything runs in the prefix, because replacing a loaded DLL in place can crash a running game.
set -u
M="$HOME/wine-patch/metalsharp"; DLL="$1"
if ps -axo command | grep -F -e 'RelicCardinal.exe' -e 'msbridge.exe' -e 'app-live/MetalSharp-Wine.app/Contents/lib/wine/../../bin/wineserver' | grep -v grep >/dev/null; then
  echo "AoE4 / the MetalSharp prefix is running - not swapping"; exit 1
fi
cp "$DLL" "$M/app-live/MetalSharp-Wine.app/Contents/lib/wine/aarch64-windows/libarm64ecfex.dll"
cp "$DLL" "$M/pfx/drive_c/windows/system32/libarm64ecfex.dll"
cmp -s "$DLL" "$M/app-live/MetalSharp-Wine.app/Contents/lib/wine/aarch64-windows/libarm64ecfex.dll" && echo "installed $(basename "$DLL")"
