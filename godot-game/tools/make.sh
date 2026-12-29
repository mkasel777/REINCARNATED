#!/bin/zsh
# Rebuilds world/ from the web game's files. Usage: tools/make.sh  (or ONLY=hall,bed tools/make.sh)
set -e
here=${0:A:h:h}; godot="$here/../godot-engine/Godot.app/Contents/MacOS/Godot"; export RAW=${RAW:-$(mktemp -d)}
[[ -f $RAW/map.json ]] || { node "$here/tools/convert.js" "$here/../reincarnated" "$RAW"; cp "$here/tools/noise.json" "$RAW/"; }
"$godot" --path "$here" --resolution 320x200 -s res://tools/bake.gd
