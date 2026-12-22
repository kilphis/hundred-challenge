#!/bin/zsh
# スズメの3D飛行を配信してブラウザで開く。http://localhost:8086/
#   ./run.sh             ふつうに起動(ビルドしてから配信)
#   ./run.sh --develop   開発モード(操作の記録・Esc の一時停止中にメモ欄。記録は dist/feedback/ に保存)
# 初回は npm install が走る。街のデータはネットから読む(PLATEAU の配信)ので、つながっていること。
cd "${0:A:h}" || exit 1
[ -d node_modules ] || npm install || exit 1
npm run build || exit 1
exec uv run --no-project ../../_devkit/serve.py dist --port 8086 --app 86 --no-isolation --open "$@"
