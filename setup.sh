#!/bin/bash
# usage: setup.sh [appid]   (default 1466860, Age of Empires IV; the games are in games/)
# Sets up MetalSharp-Wine 18.0 with our Mullion and one game's Wine prefix, launched from Steam for Mac via Bridgeplay.
# Safe to re-run: every step checks what is already there. Read README.md first.
#
# Layout it creates (the Steam tool's run script expects exactly these paths):
#   ~/wine-patch/ms18/app       MetalSharp-Wine 18.0, untouched (downloaded + checksum + notarization checked)
#   ~/wine-patch/ms18/app-live  copy-on-write clone of app with our Mullion - what Steam runs
#   ~/wine-patch/ms18/pfx       AoE IV's Wine prefix (Windows Steam client files for the bridge, msbridge.exe)
#   ~/wine-patch/ms18/prefixes/<appid>   the same for each other game
#   ~/Library/Application Support/Steam/compatibilitytools.d/bridgeplay-proton-metalsharp-fex   the Steam tool
# An earlier setup (~/wine-patch/ms17) is only read: its prefixes are copied, with their settings and saves.
#
# Still to do afterwards: steam-tool/map-game.sh.
set -eu
K="$(cd "$(dirname "$0")" && pwd)"
M="$HOME/wine-patch/ms18"
ID="${1:-1466860}"; [ -f "$K/games/$ID.game" ] || { echo "no recipe for app $ID in games/"; exit 1; }
. "$K/games/$ID.game"
ZIP=MetalSharp-Wine-18.0-arm64.zip; URL="https://github.com/metalsharp/MetalSharp-Wine/releases/download/v18.0/$ZIP"
SHA="694def5efa7fad3af066ab53256fec407fe60ba1b2e389b65492dc1faf98f8c5"

(cd "$K" && shasum -a 256 -c SHA256SUMS)   # refuse damaged or altered binaries
if pgrep -f 'msbridge[.]exe|wine-patch/.*wineserver' >/dev/null; then echo "a Windows game is running - quit it and re-run"; exit 1; fi

step() { printf '\n== %s\n' "$*"; }

step "1/6 MetalSharp-Wine 18.0 (native ARM64 Wine + FEX + Mullion)"
if [ ! -d "$M/app/MetalSharp-Wine.app" ]; then
  mkdir -p "$M/dl"
  curl -L --fail --retry 3 -C - -o "$M/dl/$ZIP" "$URL"
  echo "$SHA  $M/dl/$ZIP" | shasum -a 256 -c - || { rm "$M/dl/$ZIP"; exit 1; }
  rm -rf "$M/app.new"; mkdir -p "$M/app.new"; ditto -x -k "$M/dl/$ZIP" "$M/app.new/"
  mv "$M/app.new" "$M/app"; rm "$M/dl/$ZIP"
fi
spctl -a -t exec "$M/app/MetalSharp-Wine.app" || { echo "MetalSharp-Wine.app failed the macOS notarization check"; exit 1; }
echo "notarized Developer ID app: OK"

step "2/6 app-live: zero-space clone with our Mullion"
[ -d "$M/app-live/MetalSharp-Wine.app" ] || {
  rm -rf "$M/app-live.new" "$M/app-live"; mkdir "$M/app-live.new"; cp -c -R "$M/app/MetalSharp-Wine.app" "$M/app-live.new/"; mv "$M/app-live.new" "$M/app-live"; }
"$K/scripts/fix-mullion.sh" || echo "warning: Mullion was not updated; the games still run, slower"

step "3/6 Wine prefix of $NAME"
/bin/bash "$K/scripts/prefix.sh" "$ID"

step "4/6 keeping the display below the camera housing"
cp "$K/display/bin/below-notch" "$M/below-notch"; chmod +x "$M/below-notch"; xattr -d com.apple.quarantine "$M/below-notch" 2>/dev/null || true

step "5/6 Steam compatibility tool (name must start with bridgeplay-proton, or Bridgeplay's launch hook ignores it)"
T="$HOME/Library/Application Support/Steam/compatibilitytools.d/bridgeplay-proton-metalsharp-fex"
mkdir -p "$T"; cp "$K/steam-tool/run" "$K/steam-tool/compatibilitytool.vdf" "$K/steam-tool/toolmanifest.vdf" "$T/"; chmod +x "$T/run"
xattr -d com.apple.quarantine "$T"/* 2>/dev/null || true   # copied from a downloaded app: Steam must be able to run it
mkdir -p "$M/games"; cp "$K/games/"*.game "$M/games/"

step "6/6 done"
echo "$NAME is ready. Still to do (once): steam-tool/map-game.sh $ID (quits and restarts Steam), then press Play in Steam."
