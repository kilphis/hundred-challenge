#!/usr/bin/env zsh
# Gigalixir(無料枠)に coins を置く。DB は Neon のまま(coins/.secret の DATABASE_URL)。
#   ./deploy.sh --setup   最初の1回: CLI を入れ、アプリを作り、秘密を Gigalixir の設定欄へ移してから deploy
#   ./deploy.sh           2回目から: いまの coins/ を deploy(無料枠は30日 deploy が無いと止まるので、月1回は流す)
#   ./deploy.sh --logs    Gigalixir 側のログを流す
#
# vault のリポジトリは 70_hundred_challenge 全体で、日のフォルダも改名されるので、そのまま push できない。
# coins/ を vault の外(STAGE)へ写し、そこを専用の git にして Gigalixir へ push する。
set -euo pipefail
cd "${0:A:h}"
DAY_DIR=$PWD
APP_FILE=$DAY_DIR/.gigalixir-app
STAGE=$HOME/.local/share/coins-gigalixir
# Neon は ap-southeast-1(シンガポール)。Gigalixir で選べる中では日本にもシンガポールにも近い Oregon
CLOUD=aws REGION=us-west-2

need_cli() {
  if ! command -v gigalixir >/dev/null; then
    echo "gigalixir の CLI を入れます(uv tool install gigalixir)"
    uv tool install gigalixir
  fi
  gigalixir account >/dev/null 2>&1 || {
    echo "Gigalixir にログインしていません。先に次を実行してください:"
    echo "  gigalixir signup   (初回だけ。カードの確認あり、無料枠では請求されない)"
    echo "  gigalixir login"
    exit 1
  }
}

setup() {
  need_cli
  if [[ ! -f $APP_FILE ]]; then
    app=$(gigalixir create --cloud=$CLOUD --region=$REGION)
    echo $app > $APP_FILE
    echo "アプリを作りました: $app"
  fi
  app=$(<$APP_FILE)
  # 秘密は画面に出さずに Gigalixir の設定欄へ。SECRET_KEY_BASE は Gigalixir が自分で作って入れる
  (
    set -a; source coins/.secret; set +a
    gigalixir config:set -a $app DATABASE_URL="$DATABASE_URL" ADMIN_PASSWORD="$ADMIN_PASSWORD" POOL_SIZE=2 PHX_HOST=$app.gigalixirapp.com >/dev/null
  )
  echo "設定欄: $(gigalixir config -a $app | grep -o '"[A-Z_]*":' | tr -d '":' | tr '\n' ' ')"
}

deploy() {
  [[ -f $APP_FILE ]] || { echo "先に ./deploy.sh --setup"; exit 1; }
  app=$(<$APP_FILE)
  mkdir -p $STAGE
  rsync -a --delete \
    --exclude .git --exclude _build --exclude deps --exclude 'coins_*.db*' \
    --exclude .secret --exclude erl_crash.dump --exclude priv/static/assets \
    --exclude 'priv/static/*-*.*' --exclude priv/static/cache_manifest.json \
    coins/ $STAGE/
  cd $STAGE
  [[ -d .git ]] || { git init -q -b main; git remote add gigalixir https://git.gigalixir.com/$app.git; }
  git add -A
  git -c user.name=deploy -c user.email=deploy@localhost commit -q --allow-empty -m "deploy $(date '+%F %T')"
  git push -f gigalixir HEAD:refs/heads/main
  echo
  print -P "%B公開 URL: https://$app.gigalixirapp.com%b  (管理画面は /admin、パスワードは coins/.secret の ADMIN_PASSWORD)"
}

case ${1:-} in
  --setup) setup; deploy ;;
  --logs) need_cli; gigalixir logs -a $(<$APP_FILE) ;;
  "") need_cli; deploy ;;
  *) sed -n 2,5p $0; exit 1 ;;
esac
