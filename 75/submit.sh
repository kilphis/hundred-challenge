#!/bin/sh
# 使い方: ./submit.sh submissions/01_baseline.csv "ベースライン(ロジスティック回帰)"
# 提出して、直後に自分の提出一覧(スコアつき)を表示する。1日の提出上限は10回。
[ $# -eq 2 ] || { echo "使い方: $0 <csv> <メッセージ>"; exit 1; }
cd "$(dirname "$0")" || exit 1
uvx --with six kaggle competitions submit titanic -f "$1" -m "$2" || exit 1
sleep 8
uvx --with six kaggle competitions submissions titanic | head -5
