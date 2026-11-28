#!/bin/sh
# game.zig → wasm32 → base64 にして ../game_wasm.js に埋め込む(file:// で開いても動くように)
set -e
cd "$(dirname "$0")"
zig build-exe game.zig -target wasm32-freestanding -O ReleaseSmall -fno-entry -rdynamic -femit-bin=game.wasm
printf 'const GAME_WASM = "%s";\n' "$(base64 < game.wasm | tr -d '\n')" > ../game_wasm.js
ls -l game.wasm | awk '{print "game.wasm", $5, "bytes"}'
