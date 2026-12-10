#!/bin/zsh
# かくす を配信してブラウザで開く。http://localhost:8071/
#   ./run.sh             ふつうに起動
#   ./run.sh --develop   開発モード(操作の記録・右にメモ欄。記録は feedback/ に保存)
cd "${0:A:h}" || exit 1
exec uv run --no-project ../_devkit/serve.py . --port 8071 --app 71 --open "$@"
