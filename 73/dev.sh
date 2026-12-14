#!/usr/bin/env bash
# 開発モード: 拡張の外のふつうのタブでゲートページを開く(仮の chrome が背景ごと動かす)。
# 操作の記録・メモ欄(右)は _devkit の --develop。
#   ?mock=idle|open|locked  状態を作り直す   ?fast=1  1分=1秒   ?to=<元のURL>
set -euo pipefail
cd "$(dirname "$0")"
./build.sh > /dev/null
echo "http://localhost:8073/gate.html?mock=idle&fast=1&to=https://x.com/home"
exec uv run --no-project ../_devkit/serve.py dist/chrome --port 8073 --app 73 --develop --open
