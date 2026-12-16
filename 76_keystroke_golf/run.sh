#!/bin/zsh
# day76 打鍵ゴルフ: ビルドして配信する。 ./run.sh [--develop] [--open] [--port 8076]
cd "${0:A:h}"
eval "$(opam env --switch=76)"
dune build web/app.bc.js 2>&1 | head -40
[ -f _build/default/web/app.bc.js ] || { echo "ビルドに失敗しました"; exit 1; }
cp -f _build/default/web/app.bc.js public/app.js
chmod u+w public/app.js
echo "→ http://localhost:8076/  (止めるときは Ctrl-C)"
exec uv run --no-project ../_devkit/serve.py public --port 8076 --app 76 --no-isolation "$@"
