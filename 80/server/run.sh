#!/bin/zsh
# ローカルだけで起動する(D1 は .wrangler/ のローカル DB。外部へは何も送らない)
cd "${0:A:h}"
[[ -d node_modules ]] || npm install
npx wrangler d1 execute chosenjo --local --file=schema.sql >/dev/null
npx wrangler dev --local --port 8787 "$@"
