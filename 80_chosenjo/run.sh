#!/bin/zsh
# 切り貼り予告状の作成画面を開く。--develop を付けると操作の記録とメモ欄が付く
cd "${0:A:h}"
uv run --no-project ../_devkit/serve.py chosenjo --port 8080 --app 80 "$@" --open
