#!/bin/zsh
# 火守を Mac のウィンドウで起動する。改名しても動くよう、自分の場所から相対で。
cd "${0:A:h}" && exec flutter run -d macos "$@"
