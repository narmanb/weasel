#!/bin/bash
# Re-sculpts everything and imports it into the game. Usage: tools/bake.sh <scratch dir>
set -e
D=${1:?scratch dir}; mkdir -p "$D"; cd "$(dirname "$0")"
python3 build_weasel.py 15000 "$D/weasel.bin" & python3 build_mouth.py "$D/mouth.bin" & python3 build_strands.py "$D/strands.bin" & wait
godot --headless --path ../game -s ../tools/import_meshes.gd -- "$D" 2>&1 | grep -iE "error" || true
