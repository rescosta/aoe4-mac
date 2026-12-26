#!/bin/bash
# Download steamclient64.dll and steamclient.dll from Valve's own update server into a folder.
# They are Valve's files, so this project does not ship them. usage: fetch-steamclient.sh <folder>
set -euo pipefail
OUT="$1"; BASE="https://client-update.steamstatic.com"
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
curl -sS --fail --retry 3 -o "$W/manifest" "$BASE/steam_client_win64"
mkdir -p "$OUT"
for pkg in $(sed -nE 's/^[[:space:]]*"(bins[a-z0-9_]*)"$/\1/p' "$W/manifest"); do
  [ -f "$W/x/steamclient64.dll" ] && [ -f "$W/x/steamclient.dll" ] && break
  block="$(sed -n "/^[[:space:]]*\"$pkg\"\$/,/}/p" "$W/manifest")"
  file="$(printf '%s\n' "$block" | sed -nE 's/^[[:space:]]*"file"[[:space:]]+"([A-Za-z0-9._-]+)"$/\1/p')"
  sha="$(printf '%s\n' "$block" | sed -nE 's/^[[:space:]]*"sha2"[[:space:]]+"([0-9a-f]{64})"$/\1/p')"
  case "$pkg" in bins_win64|bins_win32|bins_misc_win64|bins_client*|bins) ;; *) continue ;; esac
  [ -n "$file" ] && [ -n "$sha" ] || continue
  curl -sS --fail --retry 3 -o "$W/p.zip" "$BASE/$file"
  echo "$sha  $W/p.zip" | shasum -a 256 -c - >/dev/null
  unzip -q -o -j "$W/p.zip" 'steamclient64.dll' 'steamclient.dll' -d "$W/x" 2>/dev/null || true
done
for f in steamclient64.dll steamclient.dll; do
  [ -f "$W/x/$f" ] || { echo "$f not found in Valve's packages"; exit 1; }
  grep -aq 'Valve Corp' "$W/x/$f" || { echo "$f is not signed by Valve"; exit 1; }
  cp "$W/x/$f" "$OUT/$f"
done
echo "Steam client DLLs downloaded from Valve"
