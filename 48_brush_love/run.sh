#!/bin/bash
# day48 を起動する。./run.sh  (確認用: ./run.sh --test)
cd "$(dirname "$0")"
LOVE=/Applications/love.app/Contents/MacOS/love
[ -x "$LOVE" ] || LOVE=~/Applications/love.app/Contents/MacOS/love
exec "$LOVE" . "$@"
