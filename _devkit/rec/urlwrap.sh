#!/bin/zsh
# urlwrap.sh URL コマンド... … コマンド(サーバー)を裏で起動し、URL が答えたら Chrome の専用窓で開く。rec --url 用
url=$1; shift
"$@" &
until curl -s -o /dev/null "$url"; do
  kill -0 $! 2>/dev/null || exit 1   # サーバーが落ちたら諦める
  sleep 0.3
done
exec ${0:A:h}/appwin.sh "$url"
