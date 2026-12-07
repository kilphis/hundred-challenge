#!/bin/zsh
# 今日のコイン(day62)を起動する。http://localhost:4000/
#   ./run.sh              ふつうに起動
#   ./run.sh --develop    開発モード(操作の記録・メモ欄。記録は 62_daily_coin/feedback/ に保存)
#   ./run.sh --fresh      DB を空にしてから起動(記録の再生の前に使う)
#   ./run.sh --public     本番モードで起動し、Cloudflare Tunnel で https の URL を付けて公開する
#                         (DB は Neon の Postgres。接続文字列は coins/.secret の DATABASE_URL。秘密は .secret に1回だけ作って使い回す)
#                         管理画面は <URL>/admin(名前 admin、パスワードは起動時に表示)。Ctrl-C で両方止まる
cd "${0:A:h}/coins" || exit 1
PUBLIC=
for arg in "$@"; do
  case $arg in
    --develop) export DEVELOP=1 ;;
    --fresh) setopt null_glob; rm -f coins_dev.db coins_dev.db-* ;;
    --public) PUBLIC=1 ;;
  esac
done

if [[ -z $PUBLIC ]]; then
  mix ecto.migrate --quiet >/dev/null 2>&1 || mix ecto.setup
  exec mix phx.server
fi

# ---- 公開 ----
command -v cloudflared >/dev/null || brew install cloudflared
if [[ ! -f .secret ]]; then
  umask 077
  {
    echo "SECRET_KEY_BASE=$(mix phx.gen.secret)"
    echo "ADMIN_PASSWORD=$(openssl rand -base64 12 | tr -d '/+=')"
  } > .secret
fi
set -a; source .secret; set +a
[[ -n $DATABASE_URL ]] || { echo "coins/.secret に DATABASE_URL=postgresql://... がありません(Neon Console の Connect でコピー)"; exit 1; }
export MIX_ENV=prod PHX_SERVER=true PORT=${PORT:-4100}
unset DEVELOP
if pids=$(lsof -nP -iTCP:$PORT -sTCP:LISTEN -t 2>/dev/null); then
  echo "ポート $PORT はもう使われています(前の ./run.sh --public が動いたまま?)。"
  echo "前のターミナルで Ctrl-C するか、kill ${pids//$'\n'/ } で止めてからもう一度。"
  exit 1
fi

mix deps.get --only prod >/dev/null
mix compile >/dev/null || exit 1
mix assets.deploy >/dev/null || exit 1
mix ecto.migrate --quiet || exit 1

# トンネルの URL はログに出るので、そこから拾って表示する
TUNNEL_LOG=$(mktemp -t coins_tunnel)
# 一時 URL の発行は混むと 429 で断られるので、落ちたら少し待って張り直す
(
  for try in {1..8}; do
    cloudflared tunnel --no-autoupdate --url "http://127.0.0.1:$PORT" >>"$TUNNEL_LOG" 2>&1
    echo "トンネルが切れました($try 回目)。$((try * 15)) 秒後に張り直します" >&2
    sleep $((try * 15))
  done
) &
TUNNEL_PID=$!
WATCH_PID=
trap 'pkill -P $TUNNEL_PID 2>/dev/null; kill $TUNNEL_PID $WATCH_PID 2>/dev/null; rm -f "$TUNNEL_LOG"' EXIT INT TERM
(
  for i in {1..300}; do
    [[ -f $TUNNEL_LOG ]] || exit   # 本体が止まってログが消えたら探すのをやめる
    url=$(grep -o -m1 'https://[a-z0-9-]*\.trycloudflare\.com' "$TUNNEL_LOG")
    if [[ -n $url ]]; then
      print -P "\n%B公開 URL: $url%b"
      print -P "%B管理画面: $url/admin%b  (名前 admin / パスワード $ADMIN_PASSWORD)\n"
      exit
    fi
    sleep 1
  done
  echo "トンネルの URL が出ませんでした。ログ: $TUNNEL_LOG"
) &
WATCH_PID=$!

mix phx.server
