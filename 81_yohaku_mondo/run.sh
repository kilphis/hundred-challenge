#!/bin/zsh
# 余白問答を起動する。
#   ./run.sh                    … 空の窓(見本・最近ひらいたものから選ぶ)
#   ./run.sh path/to/page.html  … その HTML を開いて起動
#   ./run.sh --develop          … 開発モード(操作の記録とメモ欄。記録は feedback/)
#   ./run.sh --selftest         … 窓を開かずに、差し込みと claude -p を確かめる
args=()
for a in "$@"; do
  if [[ $a == --* ]]; then args+=("$a"); else args+=("${a:A}"); fi   # cd の前に絶対パスへ
done
cd "${0:A:h}"
cargo build --quiet --manifest-path app/Cargo.toml || exit 1
exec app/target/debug/yohaku "${args[@]}"
