#!/bin/sh
# しらゆきを歩かせる。 ./run.sh       … 遊ぶ
#                       ./run.sh edit  … Godot のエディタで開く(骨・メッシュ・ウェイトの手直し)
#                       ./run.sh check … 窓を出さずに数値で確かめる
cd "$(dirname "$0")/game" || exit 1
case "$1" in
  edit)  exec godot --path . --editor ;;
  check) godot --headless --path . --script check/rig_check.gd && exec godot --headless --path . --script check/walk_check.gd ;;
  *)     exec godot --path . ;;
esac
