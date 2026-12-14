#!/usr/bin/env bash
# 一括確認(画面は出さない。約1分半)。
#   1. gleam test            状態機械・JSON・to の検査
#   2. ゲートページを拡張の外で通す(仮の chrome。check/devpage_check.py)
#   3. 本物の Chrome 拡張として読み込んで通す(check/ext_check.py。偽ドメイン fake-x.test)
#   4. web-ext lint          Firefox の manifest
# 本物の x.com には繋がない。時間は 1分=1秒。
set -euo pipefail
cd "$(dirname "$0")"

gleam test 2>&1 | tail -2
./build.sh test > /dev/null

port=8173
uv run --no-project ../_devkit/serve.py dist/chrome --port $port --app 73 > /dev/null 2>&1 &
server=$!
trap 'kill $server 2>/dev/null || true' EXIT
sleep 1

echo "--- ゲートページ(拡張の外)"
GATE_BASE="http://localhost:$port" uv run check/devpage_check.py
echo "--- Chrome 拡張(headless)"
uv run check/ext_check.py
echo "--- Service Worker 経由の素通り(保険)"
uv run check/sw_check.py
echo "--- Firefox lint"
npx --yes web-ext lint -s dist/firefox 2>&1 | grep -E "^(errors|warnings)" || true
