#!/bin/bash
# ab/ の wav を矢印キーで切り替えて聴く。← → で前後、Space で頭から、q で終わり。
# 別のフォルダを聴くときは ./ab.sh <フォルダ>
cd "$(dirname "$0")"
DIR="${1:-ab}"
FILES=("$DIR"/*.wav)
[ -e "${FILES[0]}" ] || { echo "$DIR に wav がない"; exit 1; }
N=${#FILES[@]}; i=0; PID=""

stop() { [ -n "$PID" ] && kill "$PID" 2>/dev/null; wait "$PID" 2>/dev/null; PID=""; }
play() {
  stop
  afplay "${FILES[$i]}" & PID=$!
  printf '\r\033[K▶ %d/%d  %s   (← → 切替 / Space 頭から / q 終わり)' $((i+1)) "$N" "$(basename "${FILES[$i]}" .wav)"
}
trap 'stop; stty echo; echo; exit' INT TERM EXIT

play
while IFS= read -rsn1 k; do
  if [ "$k" = $'\e' ]; then
    read -rsn2 -t 0.1 rest
    case "$rest" in
      "[C"|"[B") i=$(( (i+1) % N )); play ;;
      "[D"|"[A") i=$(( (i+N-1) % N )); play ;;
    esac
  elif [ "$k" = " " ] || [ -z "$k" ]; then play
  elif [ "$k" = q ]; then break
  fi
done
