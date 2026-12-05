#!/bin/sh
# WASM をビルドして web/ に置く。遊ぶときは ./serve.sh
set -e
cd "$(dirname "$0")"
GOOS=js GOARCH=wasm go build -o web/arcade.wasm .
W="$(go env GOROOT)/lib/wasm/wasm_exec.js"; [ -f "$W" ] || W="$(go env GOROOT)/misc/wasm/wasm_exec.js"
cp "$W" web/
ls -la web/arcade.wasm | awk '{print "web/arcade.wasm", $5/1048576 " MB"}'
