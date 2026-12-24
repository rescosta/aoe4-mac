#!/bin/bash
# Map Age of Empires IV (Steam app 1466860) - and only it - to the bridgeplay-proton-metalsharp-fex tool.
# Steam rewrites config.vdf on exit, so this quits Steam first, backs the file up, edits it and starts Steam again.
# usage: map-aoe4.sh [undo]
set -u
C="$HOME/Library/Application Support/Steam/config/config.vdf"
# config.vdf can hold Steam login tokens: keep backups private and outside the git checkout.
umask 077
BK="$HOME/wine-patch/metalsharp/config-backups"; mkdir -p "$BK"
open "steam://exit"; for i in $(seq 1 45); do pgrep -f steam_osx >/dev/null || break; sleep 2; done
pgrep -f steam_osx >/dev/null && { echo "Steam did not quit; close it and run again"; exit 1; }
cp "$C" "$BK/config.vdf.$(date +%Y%m%d-%H%M%S)"
python3 -I - "$C" "${1:-map}" <<'PY'
import sys, re
p, mode = sys.argv[1], sys.argv[2]
s = open(p).read()
entry_re = re.compile(r'\n\t\t\t\t\t"1466860"\n\t\t\t\t\t\{\n(?:\t\t\t\t\t\t[^\n]*\n)*?\t\t\t\t\t\}')
s = entry_re.sub('', s)
if mode != 'undo':
    i = s.index('"CompatToolMapping"'); j = s.index('{', i) + 1
    s = s[:j] + ('\n\t\t\t\t\t"1466860"\n\t\t\t\t\t{\n\t\t\t\t\t\t"name"\t\t"bridgeplay-proton-metalsharp-fex"\n'
                 '\t\t\t\t\t\t"config"\t\t""\n\t\t\t\t\t\t"priority"\t\t"250"\n\t\t\t\t\t}') + s[j:]
open(p, 'w').write(s)
print("AoE4 mapping:", "removed (back to Bridgeplay default)" if mode == 'undo' else "bridgeplay-proton-metalsharp-fex")
PY
open -g -a Steam
