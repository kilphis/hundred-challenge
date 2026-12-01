#!/bin/sh
# WASM をビルドして web/ に置く。iPad からは同じ Wi-Fi の Mac の IP で開く
set -e
cd "$(dirname "$0")"
GOOS=js GOARCH=wasm go build -o web/game.wasm .
cp "$(go env GOROOT)/lib/wasm/wasm_exec.js" web/
IP=$(ipconfig getifaddr en0 2>/dev/null || echo localhost)
echo "→ http://$IP:8049  (Ctrl-C で停止)"
lsof -ti tcp:8049 | xargs kill 2>/dev/null || true
cd web && exec python3 -m http.server 8049
