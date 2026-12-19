#!/bin/zsh
# 影の長さクイズを配信してブラウザで開く。http://localhost:8082/
#   ./run.sh             ふつうに起動
#   ./run.sh --develop   開発モード(操作の記録・右にメモ欄。記録は web/feedback/ に保存)
cd "${0:A:h}" || exit 1
[[ -f web/quiz.wasm ]] || ./build.sh || exit 1
exec uv run --no-project ../_devkit/serve.py web --port 8082 --app 82 --open "$@"
