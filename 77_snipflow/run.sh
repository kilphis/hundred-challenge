#!/bin/zsh
# 起動: ./run.sh a|b|c [ページ]  (引数なしでメニュー)。窓が開く。台本の再生 --sim や確認 --check は窓なし。
cd "${0:A:h}"
exec cargo run -q -- "$@"
