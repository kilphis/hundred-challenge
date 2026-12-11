#!/bin/zsh
# うたふ(英語の歌を読む記号)を配信してブラウザで開く。http://localhost:8072/
#   ./run.sh             ふつうに起動
#   ./run.sh --develop   開発モード(操作の記録・右にメモ欄。記録は feedback/ に保存)
# 初回だけ ./setup.sh で ruby.wasm(31MB)を取ってくる。YouTube を埋め込むので --no-isolation
cd "${0:A:h}" || exit 1
[ -f vendor/ruby+stdlib.wasm ] || ./setup.sh
exec uv run --no-project ../_devkit/serve.py . --port 8072 --app 72 --no-isolation --open "$@"
