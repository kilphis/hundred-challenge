#!/bin/zsh
# ./run.sh            手元で遊ぶ(http://localhost:8095/)
# ./run.sh --lan      同じ Wi-Fi の人も入れる
# ./run.sh --develop  開発モード(操作の記録とポーズ画面のメモ欄)
cd "${0:A:h}"
[[ -d node_modules ]] || npm ci || exit 1
./vendor.sh || exit 1
args=(--port 8095)
(( ${argv[(I)--lan]} )) && args+=(--ip 0.0.0.0)
if (( ${argv[(I)--develop]} )); then
  uv run --no-project ../_devkit/serve.py . --port 8096 --app 95 --develop --no-isolation &
  devkit=$!
  trap 'kill $devkit 2>/dev/null' EXIT INT TERM
  args+=(--var DEVKIT:http://127.0.0.1:8096)
fi
npx wrangler dev $args
