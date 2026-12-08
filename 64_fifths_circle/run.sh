#!/bin/zsh
# day64 五度圏で作曲。./run.sh で Mac アプリとして起動(初回はビルドに1分ほど)。
# ./run.sh shot → ウィンドウを開かずに shots/main.png を描き直す
# ./run.sh check → 理論のテスト
cd "$(dirname "$0")"
case "$1" in
  shot)  flutter test --update-goldens test/shot_test.dart ;;
  check) flutter test test/theory_test.dart ;;
  *)     flutter run -d macos ;;
esac
