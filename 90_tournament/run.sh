#!/bin/zsh
# 使い方: ./run.sh [--open] [--no-lan] [--no-tunnel] [--develop] [--port 8090]
#   既定: あなた(ホスト)は http://localhost:8090 を開く。友達には
#         ・同じ Wi-Fi 用の URL(LAN)と ・インターネット用の https URL(Cloudflare Tunnel)の両方を渡せる。
#   --no-lan     自分のPCだけで待ち受ける(LAN の URL を出さない)
#   --no-tunnel  インターネット用の URL を作らない
#   --develop    開発モード(操作の記録・メモ欄)。画面は _devkit/serve.py(自分のPCだけ)で配り、
#                サーバーは別ポートのまま。記録の保存口が外に開かないよう、LAN・トンネルは自動で切る
# 友達が入る URL に載るのは、このアプリのポートだけ。部屋を作れるのは、このPCのブラウザだけ(トンネル・LAN 経由は弾く)。
cd "${0:A:h}"

port=8090; lan=1; tunnel=1; develop=0; open_it=0
while (( $# )); do
  case $1 in
    --no-lan) lan=0 ;;
    --no-tunnel) tunnel=0 ;;
    --develop) develop=1 ;;
    --open) open_it=1 ;;
    --port) port=$2; shift ;;
    *) echo "知らない引数: $1"; exit 2 ;;
  esac
  shift
done
(( develop )) && { lan=0; tunnel=0; }
command -v cloudflared >/dev/null || tunnel=0
command -v gleam >/dev/null || { echo "gleam が見つかりません(brew install gleam)"; exit 1; }

if ! gleam export erlang-shipment >/tmp/tournament_build.$$ 2>&1; then
  # 日フォルダの改名で古いビルドの絶対パスが残っていることがある。作り直して1回だけやり直す
  rm -rf build && gleam export erlang-shipment >/tmp/tournament_build.$$ 2>&1 || { grep -E "^error" -A8 /tmp/tournament_build.$$; echo "ビルドに失敗しました"; rm -f /tmp/tournament_build.$$; exit 1; }
fi
rm -f /tmp/tournament_build.$$

export PORT=$port DEVELOP=$develop LAN=$lan WEB_DIR=web
lan_url=""
if (( lan )); then
  ip=$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null)
  [[ -n $ip ]] && { lan_url="http://$ip:$port"; export LAN_URL=$lan_url; }
  fw=/usr/libexec/ApplicationFirewall/socketfilterfw
  if [[ $($fw --getglobalstate 2>/dev/null) == *enabled* ]]; then
    echo "メモ: ファイアウォールが入っています。同じ Wi-Fi の友達が入れないときは、初回の「受信接続を許可しますか」で許可してください。"
  fi
fi

cf=""; srv=""; dev=""
# Ctrl-C で後片付けだけして続きを実行しないよう、INT/TERM は exit する(後片付けは EXIT で1回)
trap 'kill $cf $srv $dev 2>/dev/null; rm -f "$log"' EXIT
trap 'exit 130' INT TERM

# トンネルを先に立て、出てきた URL をサーバーに渡す(招待に載せる)
if (( tunnel )); then
  log=$(mktemp)
  cloudflared tunnel --no-autoupdate --url "http://localhost:$port" >"$log" 2>&1 &
  cf=$!
  url=""
  for i in {1..40}; do
    url=$(grep -o 'https://[a-z0-9-]*\.trycloudflare\.com' "$log" | head -1)
    [[ -n $url ]] && break
    sleep 0.5
  done
  if [[ -z $url ]]; then echo "トンネルの URL が取れませんでした(LAN だけで続けます)"; else export PUBLIC_URL=$url; fi
fi

build/erlang-shipment/entrypoint.sh run &
srv=$!

# 開発モード: 画面だけを _devkit/serve.py で配る(dev.js が差し込まれ、操作が feedback/ に保存される)
if (( develop )); then
  app=${${PWD:t}%%_*}
  uv run --no-project ../_devkit/serve.py web --port $((port + 1)) --app $app --develop &
  dev=$!
  sleep 1
  echo "開発モードの入口: http://localhost:$((port + 1))/?server=localhost:$port"
  (( open_it )) && open "http://localhost:$((port + 1))/?server=localhost:$port"
else
  sleep 1
  echo "ホストの入口: http://localhost:$port"
  [[ -n $lan_url ]] && echo "友達(同じ Wi-Fi): $lan_url"
  [[ -n ${PUBLIC_URL:-} ]] && echo "友達(インターネット): $PUBLIC_URL"
  (( open_it )) && open "http://localhost:$port"
fi
wait $srv
