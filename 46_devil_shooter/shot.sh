#!/bin/bash
# 撮影: ./shot.sh <名前> [クエリ(既定 demo)] [ミリ秒(既定 9000)] → shots/<名前>.png。console のエラーも出す
cd "$(dirname "$0")"; mkdir -p shots
CH="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
"$CH" --headless=new --use-angle=swiftshader --enable-unsafe-swiftshader --hide-scrollbars \
  --user-data-dir="$(mktemp -d)" --window-size=1280,760 --virtual-time-budget="${3:-9000}" \
  --enable-logging=stderr --v=0 --screenshot="$PWD/shots/$1.png" "file://$PWD/index.html?${2:-demo}" 2>&1 \
  | grep "CONSOLE" | grep -v "Babylon.js v" | head -20
echo "shots/$1.png"
