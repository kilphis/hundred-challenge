#!/bin/bash
# 斜め上版。 ./run.sh  /  ./run.sh --shot shots/a.png --at 40
cd "$(dirname "$0")"
LOVE=/Applications/love.app/Contents/MacOS/love
[ -x "$LOVE" ] || LOVE=~/Applications/love.app/Contents/MacOS/love
case " $* " in
  *" --shot "*) export SDL_MAC_BACKGROUND_APP=1 ;;
esac
exec "$LOVE" . "$@"
