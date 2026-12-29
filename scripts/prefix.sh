#!/bin/bash
# usage: prefix.sh <appid>   (setup.sh runs it) Makes or refreshes the Wine prefix of one game in games/<appid>.game.
set -eu
K="$(cd "$(dirname "$0")/.." && pwd)"; M="$HOME/wine-patch/ms17"; OLD="$HOME/wine-patch/metalsharp"
ID="$1"; . "$K/games/$ID.game"; P="$M/${PREFIX:-prefixes/$ID}"
OUT="$M/out"; MSBRIDGE="$K/steam-bridge/msbridge.exe"; [ -f "$OUT/msbridge.exe" ] && MSBRIDGE="$OUT/msbridge.exe"
A="$M/app-live/MetalSharp-Wine.app/Contents"; WINE="$A/MacOS/wine"; export WINEPREFIX="$P" WINEDEBUG=-all

/bin/bash "$K/scripts/check-prefix.sh" "$ID" "$P" "$HOME/Library/Application Support/Steam/steamapps/compatdata/$ID/pfx"
if [ ! -d "$P/drive_c" ]; then
  mkdir -p "$(dirname "$P")"
  if [ "$ID" = 1466860 ] && [ -d "$OLD/pfx/drive_c" ]; then
    echo "copying the settings and saves of the MetalSharp 5.0 setup"
    rm -rf "$P.new"; cp -c -R "$OLD/pfx" "$P.new"; mv "$P.new" "$P"; "$WINE" wineboot -u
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
  mine="$U/$SAVES"; cloud="$HOME/Library/Application Support/Steam/steamapps/compatdata/$ID/pfx/drive_c/users/steamuser/$SAVES"
  if [ -L "$mine" ]; then :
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
  for d in "${STEAMCLIENT_DIR:-}" "$M/pfx/drive_c/WineForge/NativeSteam" "$M/prefixes/"*"/drive_c/WineForge/NativeSteam" \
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
cp "$MSBRIDGE" "$P/drive_c/WineForge/msbridge.exe"
# Retina: Windows programs see the display's real pixels. Only set once, so your own choice stays (README, "Retina").
if ! "$WINE" reg query 'HKCU\Software\Wine\Mac Driver' /v RetinaMode >/dev/null 2>&1; then
  "$WINE" reg add 'HKCU\Software\Wine\Mac Driver' /v RetinaMode /d "${AOE4_RETINA:-y}" /f
fi
# What the game itself needs in the prefix (registry keys, its shop's app...), from its recipe. GAMEDIR is its folder in Steam.
if declare -F prepare >/dev/null; then
  GAMEDIR="$HOME/Library/Application Support/Steam/steamapps/common/$FOLDER"
  while IFS= read -r lib; do [ -d "$lib/steamapps/common/$FOLDER" ] && GAMEDIR="$lib/steamapps/common/$FOLDER"; done \
    < <(sed -nE 's/^[[:space:]]*"path"[[:space:]]+"(.*)"/\1/p' "$HOME/Library/Application Support/Steam/steamapps/libraryfolders.vdf" 2>/dev/null)
  prepare
fi
"$A/MacOS/wineserver" -k 2>/dev/null || true
