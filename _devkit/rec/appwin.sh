#!/bin/sh
# appwin.sh URL [幅,高さ] … Chrome の専用窓(アドレスバーなし・録画用の別プロフィール)で URL を開く。
# いつもの Chrome とは別のプロセスになるので、rec がその窓だけを撮れる・閉じれば止まる。
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
[ -x "$CHROME" ] || { open "$1"; exit; }
exec "$CHROME" --app="$1" --user-data-dir="${TMPDIR:-/tmp}/devkit-appwin" \
  --no-first-run --no-default-browser-check --window-size="${2:-1280,800}" >/dev/null 2>&1
