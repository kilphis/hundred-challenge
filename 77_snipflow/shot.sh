#!/bin/zsh
# 窓を出さずに画面を撮る(画面外の窓を Metal で描いて読む)。
# 使い方: ./shot.sh <a|b|c|menu> '<打鍵の台本>' shots/出力.png [リズムの経過秒] [ページ番号]
cd "${0:A:h}"
exec cargo run -q --features shot --bin shot -- "$@"
