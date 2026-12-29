#!/bin/bash
# usage: setup.sh [appid]   (default 1466860, Age of Empires IV; the games are in games/)
# Sets up MetalSharp ARM64 + patched FEX and one game's Wine prefix, launched from Steam for Mac via Bridgeplay.
# Safe to re-run: every step checks what is already there. Read README.md first.
#
# Layout it creates (the Steam tool's run script expects exactly these paths):
#   ~/wine-patch/ms17/app       MetalSharp-Wine 17.0, untouched (downloaded + checksum + notarization checked)
#   ~/wine-patch/ms17/app-live  copy-on-write clone of app with the patched FEX DLL - what Steam runs
#   ~/wine-patch/ms17/pfx       AoE IV's Wine prefix (Windows Steam client files for the bridge, msbridge.exe, FEX DLL)
#   ~/wine-patch/ms17/prefixes/<appid>   the same for each other game
#   ~/Library/Application Support/Steam/compatibilitytools.d/bridgeplay-proton-metalsharp-fex   the Steam tool
#
# Steps you still do yourself afterwards (see README): steam-tool/map-game.sh, scripts/net-fix.sh.
set -eu
K="$(cd "$(dirname "$0")" && pwd)"
M="$HOME/wine-patch/ms17"
ID="${1:-1466860}"; [ -f "$K/games/$ID.game" ] || { echo "no recipe for app $ID in games/"; exit 1; }
. "$K/games/$ID.game"
URL="https://github.com/metalsharp/MetalSharp-Wine/releases/download/v17.0/MetalSharp-Wine-17.0-arm64.zip"
SHA="58cf423adc02731d9ab285d2b47c30d16eb6826c834c2f0e4ba512dba08fe6a9"
# Use binaries you built yourself (scripts/build-local.sh) when they exist, else the prebuilt ones.
OUT="$M/out"
PATCHES="$(cat "$K"/fex/patches/*.patch | shasum -a 256 | cut -c1-64)"   # a FEX built from other patches is not used
FEXDLL="$K/fex/bin/libarm64ecfex-aoe4.dll"; [ "$(cat "$OUT/fex-patches.sha256" 2>/dev/null)" = "$PATCHES" ] && FEXDLL="$OUT/libarm64ecfex-aoe4.dll"
NOTCH="$K/display/bin/below-notch"; [ -f "$OUT/below-notch" ] && NOTCH="$OUT/below-notch"
echo "FEX:      $FEXDLL"
mkdir -p "$M"

(cd "$K" && shasum -a 256 -c SHA256SUMS)   # refuse damaged or altered binaries

step() { printf '\n== %s\n' "$*"; }

step "1/7 MetalSharp-Wine 17.0 (native ARM64 Wine + FEX + Mullion D3D12)"
if [ ! -d "$M/app/MetalSharp-Wine.app" ]; then
  mkdir -p "$M/dl"
  curl -L --fail --retry 3 -C - -o "$M/dl/MetalSharp-Wine-17.0-arm64.zip" "$URL"
  echo "$SHA  $M/dl/MetalSharp-Wine-17.0-arm64.zip" | shasum -a 256 -c - || { rm "$M/dl/MetalSharp-Wine-17.0-arm64.zip"; exit 1; }
  rm -rf "$M/app.new"; mkdir -p "$M/app.new"; ditto -x -k "$M/dl/MetalSharp-Wine-17.0-arm64.zip" "$M/app.new/"
  mv "$M/app.new" "$M/app"; rm "$M/dl/MetalSharp-Wine-17.0-arm64.zip"
fi
spctl -a -t exec "$M/app/MetalSharp-Wine.app" || { echo "MetalSharp-Wine.app failed the macOS notarization check"; exit 1; }
echo "notarized Developer ID app: OK"

step "2/7 app-live: zero-space clone with the patched FEX"
[ -d "$M/app-live/MetalSharp-Wine.app" ] || { mkdir -p "$M/app-live"; cp -c -R "$M/app/MetalSharp-Wine.app" "$M/app-live/"; }
if pgrep -f 'RelicCardinal.exe|msbridge.exe' >/dev/null; then echo "a game is running - quit it and re-run"; exit 1; fi
cp "$FEXDLL" "$M/app-live/MetalSharp-Wine.app/Contents/lib/wine/aarch64-windows/libarm64ecfex.dll"
"$K/scripts/fix-audio.sh" || echo "warning: the audio driver was not fixed; keep the game's voice chat off"
"$K/scripts/fix-wine.sh" || echo "warning: Wine was not fixed; the game still runs"

step "3/7 Wine prefix of $NAME"
/bin/bash "$K/scripts/prefix.sh" "$ID"

step "5/7 FEX tuning"
[ -f "$M/extra.env" ] || printf '# read by the Steam tool at every launch\nFEX_EXP_SKIP_CALLRET_RESET=1\nFEX_EXP_FASTRAISE=0\n' > "$M/extra.env"
grep -q FEX_EXP_FASTRAISE "$M/extra.env" || printf '\nFEX_EXP_FASTRAISE=0\n' >> "$M/extra.env"   # faster exceptions on 17.0
"$K/scripts/fix-mullion.sh" || echo "warning: Mullion was not updated; the game still runs"
cat "$M/extra.env"

cp "$NOTCH" "$M/below-notch"; chmod +x "$M/below-notch"; xattr -d com.apple.quarantine "$M/below-notch" 2>/dev/null || true

step "6/7 Steam compatibility tool (name must start with bridgeplay-proton, or Bridgeplay's launch hook ignores it)"
T="$HOME/Library/Application Support/Steam/compatibilitytools.d/bridgeplay-proton-metalsharp-fex"
mkdir -p "$T"; cp "$K/steam-tool/run" "$K/steam-tool/compatibilitytool.vdf" "$K/steam-tool/toolmanifest.vdf" "$T/"; chmod +x "$T/run"
xattr -d com.apple.quarantine "$T"/* 2>/dev/null || true   # copied from a downloaded app: Steam must be able to run it
cp "$K/scripts/"*.sh "$M/" 2>/dev/null || true; chmod +x "$M/"*.sh
mkdir -p "$M/games"; cp "$K/games/"*.game "$M/games/"

step "7/7 done"
echo "$NAME is ready. Still to do (once): steam-tool/map-game.sh $ID (quits and restarts Steam), then press Play in Steam."
[ "$ID" != 1466860 ] || cat <<'EOF'
  - scripts/net-fix.sh is optional; read README "Security notes" first. Turns off certificate revocation checks inside
    AoE IV's Wine prefix only. Without it the game's online session can drop.
  - Pick the highest resolution in the game's graphics options (Retina). Black screen: see README "Black screen".
EOF
