#!/bin/sh
# Drapes everybody's clothes, three garments at a time: cloth.sh [person ...]
cd "$(dirname "$0")"; B="/c/Program Files/Blender Foundation/Blender 5.3"
[ $# = 0 ] && set -- player_suit player_red player_coat player_bull
for g in ${GARMENTS:-4 5}; do for w in "$@"; do CLOTH_QUALITY=4 timeout 90 "$B/blender.exe" -b --factory-startup --python-exit-code 1 -P cloth.py -- out/models $w $g 48 2>&1 | grep -E "Error|error|line|stopped|moved" & done; wait; done
for w in "$@"; do "$B/5.3/python/bin/python.exe" join.py out/models $w & done; wait
