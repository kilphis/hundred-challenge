#!/bin/zsh
# レシート冷蔵庫(Safari 版)を起動する。iPad の Safari から Mac の LAN アドレスを開く。
cd "${0:A:h}"
swift build -c release 2>&1 | tail -1
exec uv run --no-project web/serve.py
