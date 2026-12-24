#!/bin/bash
# Rebuild the "AoE IV on MetalSharp ARM64 + patched FEX, launched from Steam for Mac via Bridgeplay" setup.
# Safe to re-run: every step checks what is already there. Read README.md first.
#
# Layout it creates (the Steam tool's run script expects exactly these paths):
#   ~/wine-patch/metalsharp/app       MetalSharp-Wine 5.0, untouched (downloaded + checksum + notarization checked)
#   ~/wine-patch/metalsharp/app-live  copy-on-write clone of app with the patched FEX DLL - what Steam runs
#   ~/wine-patch/metalsharp/pfx       the Wine prefix (Windows Steam client files for the bridge, msbridge.exe, FEX DLL)
#   ~/Library/Application Support/Steam/compatibilitytools.d/bridgeplay-proton-metalsharp-fex   the Steam tool
#
# Steps you still do yourself afterwards (see README): steam-tool/map-aoe4.sh, scripts/net-fix.sh.
set -eu
K="$(cd "$(dirname "$0")" && pwd)"
M="$HOME/wine-patch/metalsharp"
URL="https://github.com/metalsharp/MetalSharp-Wine/releases/download/v5.0/MetalSharp-Wine-5.0-arm64.zip"
SHA="a6298e15aa4f98e76486f6988f6d14943cfc41721e238c2426dde5c5a5597889"
FEXDLL="$K/fex/bin/libarm64ecfex-aoe4.dll"
mkdir -p "$M"

(cd "$K" && shasum -a 256 -c SHA256SUMS)   # refuse damaged or altered binaries

step() { printf '\n== %s\n' "$*"; }

step "1/7 MetalSharp-Wine 5.0 (native ARM64 Wine 11.20 + FEX + Mullion D3D12)"
if [ ! -d "$M/app/MetalSharp-Wine.app" ]; then
  mkdir -p "$M/dl"
  [ -f "$M/dl/MetalSharp-Wine-5.0-arm64.zip" ] || curl -L --fail -o "$M/dl/MetalSharp-Wine-5.0-arm64.zip" "$URL"
  echo "$SHA  $M/dl/MetalSharp-Wine-5.0-arm64.zip" | shasum -a 256 -c -
  mkdir -p "$M/app"; ditto -x -k "$M/dl/MetalSharp-Wine-5.0-arm64.zip" "$M/app/"
fi
spctl -a -t exec "$M/app/MetalSharp-Wine.app" || { echo "MetalSharp-Wine.app failed the macOS notarization check"; exit 1; }
echo "notarized Developer ID app: OK"

step "2/7 app-live: zero-space clone with the patched FEX"
[ -d "$M/app-live/MetalSharp-Wine.app" ] || { mkdir -p "$M/app-live"; cp -c -R "$M/app/MetalSharp-Wine.app" "$M/app-live/"; }
if pgrep -f 'RelicCardinal.exe|msbridge.exe' >/dev/null; then echo "AoE4 is running - quit it and re-run"; exit 1; fi
cp "$FEXDLL" "$M/app-live/MetalSharp-Wine.app/Contents/lib/wine/aarch64-windows/libarm64ecfex.dll"
WINE="$M/app-live/MetalSharp-Wine.app/Contents/MacOS/wine"; export WINEPREFIX="$M/pfx" WINEDEBUG=-all

step "3/7 Wine prefix"
[ -d "$M/pfx/drive_c" ] || "$WINE" wineboot -i
cp "$FEXDLL" "$M/pfx/drive_c/windows/system32/libarm64ecfex.dll"

step "4/7 Windows Steam client files for MetalSharp's native Steam bridge (no login needed)"
ST="$M/pfx/drive_c/Program Files (x86)/Steam"
[ -f "$ST/steamclient64.dll" ] || "$WINE" "$M/app/MetalSharp-Wine.app/Contents/share/metalsharp/steam/SteamSetup.exe" /S
mkdir -p "$M/pfx/drive_c/WineForge/NativeSteam"
cp "$ST/steamclient64.dll" "$ST/steamclient.dll" "$M/pfx/drive_c/WineForge/NativeSteam/"
cp "$K/steam-bridge/msbridge.exe" "$M/pfx/drive_c/WineForge/msbridge.exe"
"$M/app-live/MetalSharp-Wine.app/Contents/MacOS/wineserver" -k 2>/dev/null || true

step "5/7 FEX tuning"
[ -f "$M/extra.env" ] || printf '# read by the Steam tool at every launch\nFEX_EXP_SKIP_CALLRET_RESET=1\n' > "$M/extra.env"
cat "$M/extra.env"

step "6/7 Steam compatibility tool (name must start with bridgeplay-proton, or Bridgeplay's launch hook ignores it)"
T="$HOME/Library/Application Support/Steam/compatibilitytools.d/bridgeplay-proton-metalsharp-fex"
mkdir -p "$T"; cp "$K/steam-tool/run" "$K/steam-tool/compatibilitytool.vdf" "$K/steam-tool/toolmanifest.vdf" "$T/"; chmod +x "$T/run"
cp "$K/scripts/"*.sh "$M/" 2>/dev/null || true; chmod +x "$M/"*.sh

step "7/7 done"
cat <<'EOF'
Still to do (once):
  1. steam-tool/map-aoe4.sh     maps only AoE IV to the new tool (quits and restarts Steam)
  2. scripts/net-fix.sh         optional; read README "Security notes" first. Turns off certificate revocation checks
                                inside this Wine prefix only. Without it the game's online session can drop.
  3. Start AoE IV from Steam. If the screen is black after the accessibility page, see README "Black screen".
EOF
