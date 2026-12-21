#!/bin/zsh
# ハムクラフトを配信してブラウザで開く。http://localhost:8083/
#   ./run.sh             ふつうに起動(web/ が無ければビルド)
#   ./run.sh --develop   開発モード(操作の記録・右にメモ欄。記録は web/feedback/ に保存)
#   ./run.sh --rebuild   ソースを変えたあとビルドし直して起動
cd "${0:A:h}" || exit 1
args=()
rebuild=0
for a in "$@"; do [[ $a == --rebuild ]] && rebuild=1 || args+=("$a"); done
[[ -d node_modules ]] || npm install || exit 1
if (( rebuild )) || [[ ! -f web/index.html ]]; then npm run build || exit 1; fi
exec uv run --no-project ../_devkit/serve.py web --port 8083 --app 83 --open "${args[@]}"
