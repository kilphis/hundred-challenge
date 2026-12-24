#!/bin/zsh
# ./deploy.sh          Cloudflare に公開する(初回は先に npx wrangler login)
# ./deploy.sh --local  公開せず、手元で Cloudflare と同じ配信を試す
cd "${0:A:h}"
./build.sh || exit 1
if [[ $1 == --local ]]; then
  exec npx -y wrangler@4 dev --port 8794
fi
exec npx -y wrangler@4 deploy
