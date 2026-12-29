#!/bin/bash
# Rebuild the "AoE IV on MetalSharp ARM64 + patched FEX, launched from Steam for Mac via Bridgeplay" setup.
# Safe to re-run: every step checks what is already there. Read README.md first.
#
# Layout it creates (the Steam tool's run script expects exactly these paths):
#   ~/wine-patch/ms17/app       MetalSharp-Wine 17.0, untouched (downloaded + checksum + notarization checked)
#   ~/wine-patch/ms17/app-live  copy-on-write clone of app with the patched FEX DLL - what Steam runs
#   ~/wine-patch/ms17/pfx       the Wine prefix (Windows Steam client files for the bridge, msbridge.exe, FEX DLL)
#   ~/Library/Application Support/Steam/compatibilitytools.d/bridgeplay-proton-metalsharp-fex   the Steam tool
#
# Steps you still do yourself afterwards (see README): steam-tool/map-aoe4.sh, scripts/net-fix.sh.
set -eu
K="$(cd "$(dirname "$0")" && pwd)"
M="$HOME/wine-patch/ms17"
OLD="$HOME/wine-patch/metalsharp"   # an earlier setup with MetalSharp 5.0: its prefix is copied, never changed
URL="https://github.com/metalsharp/MetalSharp-Wine/releases/download/v17.0/MetalSharp-Wine-17.0-arm64.zip"
SHA="58cf423adc02731d9ab285d2b47c30d16eb6826c834c2f0e4ba512dba08fe6a9"
# Use binaries you built yourself (scripts/build-local.sh) when they exist, else the prebuilt ones.
OUT="$M/out"
PATCHES="$(cat "$K"/fex/patches/*.patch | shasum -a 256 | cut -c1-64)"   # a FEX built from other patches is not used
FEXDLL="$K/fex/bin/libarm64ecfex-aoe4.dll"; [ "$(cat "$OUT/fex-patches.sha256" 2>/dev/null)" = "$PATCHES" ] && FEXDLL="$OUT/libarm64ecfex-aoe4.dll"
MSBRIDGE="$K/steam-bridge/msbridge.exe"; [ -f "$OUT/msbridge.exe" ] && MSBRIDGE="$OUT/msbridge.exe"
NOTCH="$K/display/bin/below-notch"; [ -f "$OUT/below-notch" ] && NOTCH="$OUT/below-notch"
echo "FEX:      $FEXDLL"; echo "msbridge: $MSBRIDGE"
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
if pgrep -f 'RelicCardinal.exe|msbridge.exe' >/dev/null; then echo "AoE4 is running - quit it and re-run"; exit 1; fi
cp "$FEXDLL" "$M/app-live/MetalSharp-Wine.app/Contents/lib/wine/aarch64-windows/libarm64ecfex.dll"
"$K/scripts/fix-audio.sh" || echo "warning: the audio driver was not fixed; keep the game's voice chat off"
"$K/scripts/fix-wine.sh" || echo "warning: Wine was not fixed; the game still runs"
WINE="$M/app-live/MetalSharp-Wine.app/Contents/MacOS/wine"; export WINEPREFIX="$M/pfx" WINEDEBUG=-all

step "3/7 Wine prefix"
if [ ! -d "$M/pfx/drive_c" ]; then
  if [ -d "$OLD/pfx/drive_c" ]; then
    echo "copying the settings and saves of the MetalSharp 5.0 setup"
    rm -rf "$M/pfx.new"; cp -c -R "$OLD/pfx" "$M/pfx.new"; mv "$M/pfx.new" "$M/pfx"; "$WINE" wineboot -u
  else
    "$WINE" wineboot -i
  fi
fi
cp "$FEXDLL" "$M/pfx/drive_c/windows/system32/libarm64ecfex.dll"
# Wine links the prefix's Documents to the Mac's ~/Documents. Give the game its own folder instead.
DOCS="$M/pfx/drive_c/users/$(id -un)/Documents"
if [ -L "$DOCS" ]; then rm "$DOCS"; mkdir -p "$DOCS"; fi

step "4/7 Windows Steam client files for MetalSharp's native Steam bridge (no login needed)"
mkdir -p "$M/pfx/drive_c/WineForge/NativeSteam"
# Only two DLLs are needed, not a Windows Steam. Take them from STEAMCLIENT_DIR or a Windows Steam in a CrossOver
# bottle when there is one, else download them from Valve.
NS="$M/pfx/drive_c/WineForge/NativeSteam"
if [ ! -f "$NS/steamclient64.dll" ] || [ ! -f "$NS/steamclient.dll" ]; then
  found=""
  for d in "${STEAMCLIENT_DIR:-}" "$HOME/Library/Application Support/CrossOver/Bottles/"*"/drive_c/Program Files (x86)/Steam"; do
    [ -n "$d" ] && [ -f "$d/steamclient64.dll" ] && [ -f "$d/steamclient.dll" ] && { found="$d"; break; }
  done
  if [ -n "$found" ]; then
    echo "Steam client DLLs from: $found"
    cp "$found/steamclient64.dll" "$found/steamclient.dll" "$NS/"
  else
    "$K/scripts/fetch-steamclient.sh" "$NS"
  fi
fi
cp "$MSBRIDGE" "$M/pfx/drive_c/WineForge/msbridge.exe"
# Retina: Windows programs see the display's real pixels. Only set once, so your own choice stays (README, "Retina").
if ! "$WINE" reg query 'HKCU\Software\Wine\Mac Driver' /v RetinaMode >/dev/null 2>&1; then
  "$WINE" reg add 'HKCU\Software\Wine\Mac Driver' /v RetinaMode /d "${AOE4_RETINA:-y}" /f
fi
"$M/app-live/MetalSharp-Wine.app/Contents/MacOS/wineserver" -k 2>/dev/null || true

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

step "7/7 done"
cat <<'EOF'
Still to do (once):
  1. steam-tool/map-aoe4.sh     maps only AoE IV to the new tool (quits and restarts Steam)
  2. scripts/net-fix.sh         optional; read README "Security notes" first. Turns off certificate revocation checks
                                inside this Wine prefix only. Without it the game's online session can drop.
  3. Start AoE IV from Steam and pick the highest resolution in the game's graphics options (Retina). If the screen is black after the accessibility page, see README "Black screen".
EOF
