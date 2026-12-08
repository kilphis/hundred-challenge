#!/bin/zsh
# 巡回セールスマンの街。ビルドして配信し、ブラウザで開く。http://localhost:8065/
#   ./run.sh             ふつうに起動
#   ./run.sh --develop   開発モード(操作の記録・右にメモ欄。記録は dist/feedback/ に保存)
#   npm run dev          コードを直しながら見るとき(Vite。保存で即反映)
cd "${0:A:h}" || exit 1
[[ -d node_modules ]] || npm install
npm run build --silent || exit 1
exec uv run --no-project ../_devkit/serve.py dist --port 8065 --app 65 --open "$@"
