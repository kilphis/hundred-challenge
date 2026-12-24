#!/bin/zsh
# Cloudflare に公開する(初回は先に npx wrangler login)
cd "${0:A:h}"
[[ -d node_modules ]] || npm ci || exit 1
./vendor.sh && node test.mjs >/dev/null || exit 1
exec npx wrangler deploy
