#!/bin/bash
# 撮影: ./shot.sh <名前> [クエリ(既定 demo=8&at=18)] [ミリ秒(既定 15000)] → shots/<名前>.png
# ウィンドウを開かず、ヘッドレス Chrome で WASM 版を撮る。先に ./build_web.sh
cd "$(dirname "$0")"; mkdir -p shots
PORT=8761
if ! curl -s -o /dev/null "http://localhost:$PORT/"; then
  (cd web && uv run --no-project python -m http.server $PORT >/dev/null 2>&1 &)
  sleep 1.5
fi
CH="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
"$CH" --headless=new --use-angle=swiftshader --enable-unsafe-swiftshader --hide-scrollbars \
  --user-data-dir="$(mktemp -d)" --window-size=1280,720 --virtual-time-budget="${3:-15000}" \
  --autoplay-policy=no-user-gesture-required \
  --enable-logging=stderr --v=0 --screenshot="$PWD/shots/$1.png" "http://localhost:$PORT/index.html?${2:-demo=8&at=18}" 2>&1 \
  | grep "CONSOLE" | head -20
echo "shots/$1.png"
