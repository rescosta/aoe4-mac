#!/bin/bash
# AoE IV backend fix for the isolated MetalSharp-Wine prefix ONLY (~/wine-patch/ms18/pfx).
# Source: github.com/tarikbc/ageofempires-android, docs/research/archive/NETWORK.md part 3.
# Skips certificate *revocation* checks for WinINet/WinHTTP defaults inside this Wine prefix. Under emulation each TLS
# handshake to the game's servers otherwise takes 5-19 s and the session breaks ~40 s after start
# (errno=10038, SSL_ERROR_SYSCALL, "server connection" errors). Encryption and certificate validation stay on.
# macOS, Bridgeplay and other programs are not affected. Undo: run with "undo".
M="$HOME/wine-patch/ms18"; export WINEPREFIX="$M/pfx" WINEDEBUG=-all
WINE="$M/app-live/MetalSharp-Wine.app/Contents/MacOS/wine"
KEY='HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
if pgrep -f 'msbridge[.]exe' >/dev/null; then echo "a game is running - quit it and re-run"; exit 1; fi
trap '"${WINE}server" -k 2>/dev/null || true' EXIT
if [ "${1:-}" = undo ]; then
  "$WINE" reg delete "$KEY" /v CertificateRevocation /f
else
  "$WINE" reg add "$KEY" /v CertificateRevocation /t REG_DWORD /d 0 /f
fi
"$WINE" reg query "$KEY" /v CertificateRevocation 2>&1 | tr -d '\r' | grep -E "REG_DWORD|unable" || echo "CertificateRevocation not set (default checking)"
