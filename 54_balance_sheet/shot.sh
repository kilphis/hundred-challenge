#!/bin/bash
# 使い方: ./shot.sh <名前> "<クエリ>"   例: ./shot.sh reveal "at=reveal"   (at=stage1〜5 / pick / reveal)
# vite preview をその場で立ててヘッドレス Chrome で撮る。出力 shots/<名前>.png
cd "$(dirname "$0")" && mkdir -p shots
npx vite build >/dev/null 2>&1
npx vite preview --port 4854 >/dev/null 2>&1 & P=$!; sleep 1.5
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --hide-scrollbars \
  --user-data-dir="$(mktemp -d)" --window-size=${W:-1280},${H:-860} --virtual-time-budget=4000 \
  --screenshot="shots/$1.png" "http://localhost:4854/?$2" >/dev/null 2>&1
kill $P; echo "shots/$1.png"
