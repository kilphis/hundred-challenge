#!/bin/zsh
# Csound 楽器図鑑を配信してブラウザで開く。http://localhost:8063/
#   ./serve.sh             ふつうに起動
#   ./serve.sh --develop   開発モード(操作の記録・右にメモ欄。記録は gui/feedback/ に保存)
cd "${0:A:h}" || exit 1
exec uv run --no-project ../../_devkit/serve.py . --port 8063 --app 63 --open "$@"
