#!/bin/bash
# 使い方: ./shot.sh <名前> "<クエリ>"  例: ./shot.sh aco "seed=7&n=40&algo=aco&speed=6"
# ウィンドウは開かない(ヘッドレス Chrome)。出力 shots/<名前>.png。待ち時間は T=ミリ秒(既定 6000)
cd "$(dirname "$0")" && mkdir -p shots
npx vite build >/dev/null 2>&1
npx vite preview --port 4865 >/dev/null 2>&1 & P=$!; sleep 1.5
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --hide-scrollbars \
  --user-data-dir="$(mktemp -d)" --window-size=${W:-1440},${H:-900} --virtual-time-budget=${T:-6000} \
  --screenshot="shots/$1.png" "http://localhost:4865/?$2" >/dev/null 2>&1
kill $P; echo "shots/$1.png"
