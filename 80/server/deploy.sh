#!/bin/zsh
# Cloudflare に公開する(Worker + D1 + 静的アセット ../chosenjo)。先に `npx wrangler login` が要る
# 1回目: D1 を作って wrangler.toml の database_id を書き換え、表を作ってから deploy する
# 2回目以降: 表の作成(IF NOT EXISTS なので無害)と deploy だけ
set -e
cd "${0:A:h}"
export WRANGLER_HIDE_BANNER=true
[[ -d node_modules ]] || npm install
npx wrangler whoami >/dev/null 2>&1 || { echo "未ログイン: npx wrangler login を先に"; exit 1; }

if grep -q 'database_id = "00000000-0000-0000-0000-000000000000"' wrangler.toml; then
  out=$(npx wrangler d1 create chosenjo 2>&1) || { echo "$out"; exit 1; }
  id=$(echo "$out" | grep -oE '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' | head -1)
  [[ -n $id ]] || { echo "$out"; echo "database_id が読み取れません"; exit 1; }
  sed -i '' "s/00000000-0000-0000-0000-000000000000/$id/" wrangler.toml
  echo "D1 を作成: $id"
fi
npx wrangler d1 execute chosenjo --remote --file=schema.sql --yes
npx wrangler deploy
