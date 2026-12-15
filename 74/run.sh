#!/bin/sh
# しらゆきを歩かせる。 ./run.sh       … 遊ぶ
#                       ./run.sh edit  … Godot のエディタで開く(骨・メッシュ・ウェイトの手直し)
#                       ./run.sh check … 窓を出さずに数値で確かめる
#                       ./run.sh pix   … 焼いたドット絵のコマで流す(tools/pixkit/bake.py で焼く)
cd "$(dirname "$0")/game" || exit 1
case "$1" in
  edit)  exec godot --path . --editor ;;
  check) godot --headless --path . --script check/rig_check.gd && exec godot --headless --path . --script check/walk_check.gd ;;
  pix)   exec godot --path . res://pix.tscn ;;
  *)     exec godot --path . ;;
esac
