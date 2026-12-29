#!/bin/bash
# Map one Steam game - and only it - to the bridgeplay-proton-metalsharp-fex tool.
# Steam rewrites config.vdf on exit, so this quits Steam first, backs the file up, edits it and starts Steam again.
# usage: map-game.sh <appid> [undo]
set -u
ID="${1:-}"; case "$ID" in ""|*[!0-9]*) echo "usage: map-game.sh <appid> [undo]"; exit 2 ;; esac
C="$HOME/Library/Application Support/Steam/config/config.vdf"
# config.vdf can hold Steam login tokens: keep backups private and outside the git checkout.
umask 077
BK="$HOME/wine-patch/config-backups"; mkdir -p "$BK"
open "steam://exit"; for i in $(seq 1 45); do pgrep -f steam_osx >/dev/null || break; sleep 2; done
pgrep -f steam_osx >/dev/null && { echo "Steam did not quit; close it and run again"; exit 1; }
cp "$C" "$BK/config.vdf.$(date +%Y%m%d-%H%M%S)"
# perl comes with macOS; python3 needs Apple's Command Line Tools.
/usr/bin/perl -0777 -i -e '
  my $mode = shift @ARGV; my $id = shift @ARGV; $_ = <>;
  # Only touch the CompatToolMapping block: other sections can hold an entry with the same app id.
  /"CompatToolMapping"\s*\{(.*?)(?=\n\t\t\t\t\})/s or do { print; die "CompatToolMapping not found in config.vdf\n" };
  my ($from, $to, $block) = ($-[1], $+[1], $1);
  $block =~ s/\n\t{5}"$id"\n\t{5}\{\n(?:\t{6}[^\n]*\n)*?\t{5}\}//g;
  $block = "\n\t\t\t\t\t\"$id\"\n\t\t\t\t\t{\n\t\t\t\t\t\t\"name\"\t\t\"bridgeplay-proton-metalsharp-fex\"\n" .
           "\t\t\t\t\t\t\"config\"\t\t\"\"\n\t\t\t\t\t\t\"priority\"\t\t\"250\"\n\t\t\t\t\t}" . $block if $mode ne "undo";
  substr($_, $from, $to - $from) = $block; print;
' "${2:-map}" "$ID" "$C" || { echo "config.vdf was not changed"; open -g -a Steam; exit 1; }
echo "mapping of $ID: ${2:-map}"
open -g -a Steam
