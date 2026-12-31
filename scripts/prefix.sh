#!/bin/bash
# usage: prefix.sh <appid>   (setup.sh runs it) Makes or refreshes the Wine prefix of one game in games/<appid>.game.
set -eu
K="$(cd "$(dirname "$0")/.." && pwd)"; M="$HOME/wine-patch/ms18"; OLD="$HOME/wine-patch/ms17"; STEAM="$HOME/Library/Application Support/Steam"
ID="$1"; . "$K/games/$ID.game"; P="$M/${PREFIX:-prefixes/$ID}"
A="$M/app-live/MetalSharp-Wine.app/Contents"; WINE="$A/MacOS/wine"; export WINEPREFIX="$P" WINEDEBUG=-all
trap '"$A/MacOS/wineserver" -k 2>/dev/null || true' EXIT   # also after a failure: setup.sh refuses to run while Wine does
# The game can be in any Steam library; Bridgeplay's prefix is in the same one.
GAMEDIR="$STEAM/steamapps/common/$FOLDER"
while IFS= read -r lib; do [ -d "$lib/steamapps/common/$FOLDER" ] && GAMEDIR="$lib/steamapps/common/$FOLDER"; done \
  < <(sed -nE 's/^[[:space:]]*"path"[[:space:]]+"(.*)"/\1/p' "$STEAM/steamapps/libraryfolders.vdf" 2>/dev/null)
BRIDGE="${GAMEDIR%/common/*}/compatdata/$ID/pfx"

/bin/bash "$K/scripts/check-prefix.sh" "$ID" "$P" "$BRIDGE"
if [ ! -d "$P/drive_c" ]; then
  mkdir -p "$(dirname "$P")" "$M/games"
  env="games/$ID.env"
  if [ "$ID" = 1466860 ]; then
    env=extra.env; five="$HOME/wine-patch/metalsharp"   # MetalSharp 5.0: the first version, or chosen with use-ms5
    if [ -d "$five/pfx/drive_c" ] && { [ ! -d "$OLD/pfx/drive_c" ] || [ -f "$five/use-ms5" ]; }; then OLD="$five"; fi
  fi
  from="$OLD/${PREFIX:-prefixes/$ID}"
  if [ -d "$from/drive_c" ]; then
    echo "copying the settings and saves of $from, which stays as it is"
    # Without the settings of the old FEX and the old folder of prepared graphics.
    if [ -f "$OLD/$env" ] && [ ! -f "$M/$env" ]; then grep -vE 'FEX_EXP_|MULLION_SHADER_CACHE_PATH' "$OLD/$env" > "$M/$env" || true; fi
    [ "$ID" != 1466860 ] || cp -pn "$OLD"/voice-chat-off.* "$M/" 2>/dev/null || true   # voice chat was already turned off once
    rm -rf "$P.new"; cp -c -R "$from" "$P.new"; mv "$P.new" "$P"; "$WINE" wineboot -u
  else
    "$WINE" wineboot -i
  fi
fi
cp "$A/lib/wine/aarch64-windows/libarm64ecfex.dll" "$P/drive_c/windows/system32/libarm64ecfex.dll"
# Wine links the prefix's Documents to the Mac's ~/Documents. Give the game its own folder instead.
U="$P/drive_c/users/$(id -un)"; DOCS="$U/Documents"
if [ -L "$DOCS" ]; then rm "$DOCS"; mkdir -p "$DOCS"; fi

# Steam Cloud only knows the prefix in compatdata. Link the game's save folder to it, so the progress is the same here
# and in Bridgeplay. A copy of the saves is kept the first time.
if [ -n "${SAVES:-}" ]; then
  mine="$U/$SAVES"; cloud="$BRIDGE/drive_c/users/steamuser/$SAVES"
  if [ -L "$mine" ]; then
    [ "$(readlink "$mine")" = "$cloud" ] || echo "warning: the saves are in $(readlink "$mine"), not in the Steam library the game is in now"
  elif [ -e "$mine" ]; then echo "$mine is a real folder: move it away and run again"; exit 1
  else
    [ -d "$cloud" ] || { echo "open $NAME once from Steam through Bridgeplay first: its save folder is not there yet"; exit 1; }
    keep="$HOME/wine-patch/save-backups/$ID-$(date +%Y%m%d-%H%M%S)"; mkdir -p "$keep"; cp -Rp "$cloud" "$keep/"
    diff -r "$cloud" "$keep/$(basename "$cloud")" >/dev/null || { echo "the copy of the saves is not equal, stopping"; exit 1; }
    mkdir -p "$(dirname "$mine")"; ln -s "$cloud" "$mine"; echo "saves shared with Bridgeplay; copy in $keep"
  fi
fi

echo "-- Windows Steam client files for MetalSharp's native Steam bridge (no login needed)"
# Only two DLLs are needed, not a Windows Steam. Take them from STEAMCLIENT_DIR, another game's prefix or a Windows Steam
# in a CrossOver bottle when there is one, else download them from Valve.
NS="$P/drive_c/WineForge/NativeSteam"; mkdir -p "$NS"
if [ ! -f "$NS/steamclient64.dll" ] || [ ! -f "$NS/steamclient.dll" ]; then
  found=""
  for d in "${STEAMCLIENT_DIR:-}" "$M/pfx/drive_c/WineForge/NativeSteam" "$M/prefixes/"*"/drive_c/WineForge/NativeSteam" "$OLD/pfx/drive_c/WineForge/NativeSteam" \
      "$HOME/Library/Application Support/CrossOver/Bottles/"*"/drive_c/Program Files (x86)/Steam"; do
    [ -n "$d" ] && [ -f "$d/steamclient64.dll" ] && [ -f "$d/steamclient.dll" ] && { found="$d"; break; }
  done
  if [ -n "$found" ]; then
    echo "Steam client DLLs from: $found"
    cp "$found/steamclient64.dll" "$found/steamclient.dll" "$NS/"
  else
    "$K/scripts/fetch-steamclient.sh" "$NS"
  fi
fi
cp "$K/steam-bridge/msbridge.exe" "$P/drive_c/WineForge/msbridge.exe"
# Retina: Windows programs see the display's real pixels. Only set once, so your own choice stays (README, "Retina").
if ! "$WINE" reg query 'HKCU\Software\Wine\Mac Driver' /v RetinaMode >/dev/null 2>&1; then
  "$WINE" reg add 'HKCU\Software\Wine\Mac Driver' /v RetinaMode /d "${AOE4_RETINA:-y}" /f
fi
# What the game itself needs in the prefix (registry keys, its shop's app...), from its recipe. GAMEDIR is its folder in Steam.
if declare -F prepare >/dev/null; then prepare; fi
