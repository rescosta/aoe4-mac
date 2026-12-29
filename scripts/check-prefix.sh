#!/bin/bash
# usage: check-prefix.sh <appid> <our prefix> [Bridgeplay's prefix]   (prefix.sh runs it) Puts right what an earlier or interrupted install left.
# It changes only what it can prove wrong, and keeps a copy:
#   - a prefix of ours that was never finished is moved aside, not deleted. Bridgeplay's is never moved
#   - an install step that Steam has marked as done is unmarked when the program it installs is not there, so that Steam
#     runs it again. The recipe lists them: STEPS="<mark>:<program.exe> ..."
set -eu
K="$(cd "$(dirname "$0")/.." && pwd)"; ID="$1"; shift; OURS="$1"; STEPS=; . "$K/games/$ID.game"
keep="$HOME/wine-patch/config-backups"
for P in "$@"; do
  [ -d "$P/drive_c" ] || continue
  if [ ! -s "$P/system.reg" ] || [ ! -s "$P/user.reg" ] || [ ! -f "$P/drive_c/windows/system32/kernel32.dll" ]; then
    [ "$P" = "$OURS" ] || { echo "Bridgeplay's prefix looks unfinished, left as it is: $P"; continue; }
    aside="$P.unfinished-$(date +%Y%m%d-%H%M%S)"; mv "$P" "$aside"; echo "unfinished prefix moved to $aside"; continue
  fi
  for step in $STEPS; do
    mark="${step%%:*}" exe="${step#*:}"
    grep -q "^\"$mark\"=dword:" "$P/system.reg" || continue
    [ -z "$(find "$P/drive_c/Program Files" "$P/drive_c/Program Files (x86)" -iname "$exe" -print -quit 2>/dev/null)" ] || continue
    # Wine writes the registry when it ends, so an edit made while it runs would be lost.
    if pgrep -f 'wineserver' >/dev/null; then echo "$exe is missing although Steam marked it as installed: quit all Windows games and run again"; exit 1; fi
    mkdir -p "$keep"; copy="$keep/system.reg.$ID.$(date +%Y%m%d-%H%M%S)"; cp -p "$P/system.reg" "$copy"
    ID="$ID" MARK="$mark" /usr/bin/perl -0777 -i -pe '
      s{(\[Software\\\\(?:Wow6432Node\\\\)?Valve\\\\Steam\\\\Apps\\\\$ENV{ID}\][^\n]*\n(?:(?!\[)[^\n]*\n)*?)"\Q$ENV{MARK}\E"=dword:[0-9a-f]+\n}{$1}g' "$P/system.reg"
    echo "$exe was marked as installed but is missing: Steam will install it at the next start (copy: $copy)"
  done
done
