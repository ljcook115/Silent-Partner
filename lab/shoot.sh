#!/bin/sh
# Runs several shots side by side: shoot.sh "out.png who:way,... view" "..."
G=$(ls /c/Users/*/AppData/Local/Microsoft/WinGet/Packages/GodotEngine*/Godot*console.exe | tail -1)
cd "$(dirname "$0")/.."
for s in "$@"; do set -- $s; timeout 100 "$G" --path . --windowed --resolution 200x120 --script lab/shoot.gd -- "$@" 2>&1 | grep -E "ERROR|error|graphics card|at:" | grep -v -E "leak|_free_rids|RID|finalize" | head -12 & done; wait
