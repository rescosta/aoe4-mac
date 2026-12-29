#!/bin/bash
# usage: map-aoe4.sh [undo]   Kept from earlier versions: the same as map-game.sh 1466860.
exec /bin/bash "$(dirname "$0")/map-game.sh" 1466860 ${1:+"$1"}
