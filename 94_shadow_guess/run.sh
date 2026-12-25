#!/bin/zsh
# ./run.sh            遊ぶ
# ./run.sh --develop  開発モード(操作の記録とメモ欄)
cd "${0:A:h}"
exec uv run --no-project ../_devkit/serve.py . --port 8094 --no-isolation --open "$@"
