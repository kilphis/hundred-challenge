#!/bin/bash
# day67 拍で働く船。 ./run.sh  /  ./run.sh --check  /  ./run.sh --shot shots/a.png --at 40
cd "$(dirname "$0")"
LOVE=/Applications/love.app/Contents/MacOS/love
[ -x "$LOVE" ] || LOVE=~/Applications/love.app/Contents/MacOS/love
case " $* " in
  *" --shot "*) export SDL_MAC_BACKGROUND_APP=1 ;;  # 撮影中は前面に出ない
esac
exec "$LOVE" . "$@"
