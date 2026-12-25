#!/bin/zsh
# 本棚ページを配信してブラウザで開く。http://localhost:8091/
#   ./run.sh             ふつうに起動
#   ./run.sh --develop   開発モード(操作の記録・右にメモ欄)
#   DB を作り直す: uv run db/build.py   TDA を計算し直す: uv run tda/analyze.py
cd "${0:A:h}" || exit 1
exec uv run --no-project ../_devkit/serve.py . --port 8091 --app 91 --open "$@"
