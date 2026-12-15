#!/bin/sh
# 使い方: ./submit.sh <コンペ名> <csv> <メッセージ>
#   例: ./submit.sh squares-in-squares submissions/sq_01.csv "n=5 の詰め方を変えた"
# 提出して、直後に自分の提出一覧(スコアつき)を表示する。1日の提出上限はコンペごとに違う。
[ $# -eq 3 ] || { echo "使い方: $0 <コンペ名> <csv> <メッセージ>"; exit 1; }
cd "$(dirname "$0")" || exit 1
uvx --with six kaggle competitions submit "$1" -f "$2" -m "$3" || exit 1
sleep 8
uvx --with six kaggle competitions submissions "$1" | head -5
