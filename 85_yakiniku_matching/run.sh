#!/bin/zsh
# 使い方: ./run.sh [--open] [--lan] [--tunnel] [--develop] [--port 8085]
#   --lan     同じ Wi-Fi の端末から入れる(Wi-Fi が端末どうしの通信を遮断していると使えない。大学の Wi-Fi など)
#   --tunnel  Cloudflare Tunnel で、インターネット経由の https URL を作る(遮断されていても入れる)
#             外に公開されるのはこのアプリのポートだけ。--develop とは同時に使えない(記録の保存口が外に開くため)
# go run は毎回ちがう場所に実行ファイルを作る → macOS のファイアウォールの許可が毎回リセットされる。
# だから固定の場所(./yakiniku)にビルドして起動する。
cd "${0:A:h}"
go build -o yakiniku . || exit 1
codesign -s - --force yakiniku 2>/dev/null   # 署名つきにして、ファイアウォールの許可を安定させる

args=(); tunnel=0; port=8085
while (( $# )); do
  case $1 in
    --tunnel) tunnel=1 ;;
    --port) args+=("$1" "$2"); port=$2; shift ;;
    *) args+=("$1") ;;
  esac
  shift
done

if (( tunnel )) && [[ " ${args[*]} " == *" --develop "* ]]; then
  echo "--tunnel と --develop は同時に使えません(開発モードの保存口がインターネットに開いてしまうため)" >&2
  exit 1
fi

if [[ " ${args[*]} " == *" --lan "* ]]; then
  fw=/usr/libexec/ApplicationFirewall/socketfilterfw
  if [[ $($fw --getglobalstate) == *enabled* ]] && ! $fw --getappblocked "$PWD/yakiniku" 2>&1 | grep -q "permitted"; then
    echo "⚠ ファイアウォールが入っていて、この実行ファイルが未許可です。他の端末から入れません。次を実行してください:"
    echo "  sudo $fw --add $PWD/yakiniku && sudo $fw --unblockapp $PWD/yakiniku"
  fi
fi

if (( ! tunnel )); then exec ./yakiniku "${args[@]}"; fi

# --tunnel: サーバーを起動 → cloudflared をつなぎ → URL を表示。終了するとき両方止める
log=$(mktemp)
./yakiniku "${args[@]}" &
srv=$!
cloudflared tunnel --no-autoupdate --url "http://localhost:$port" >"$log" 2>&1 &
cf=$!
trap 'kill $srv $cf 2>/dev/null; rm -f "$log"' EXIT INT TERM
for i in {1..40}; do
  url=$(grep -o 'https://[a-z0-9-]*\.trycloudflare\.com' "$log" | head -1)
  [[ -n $url ]] && break
  sleep 0.5
done
if [[ -z $url ]]; then echo "トンネルの URL が取れませんでした:"; tail -5 "$log"; exit 1; fi
echo
echo "🌐 みんなが開く URL(ホストもこちらで開く): $url"
echo "   ※ URL を知っている人は誰でもこのアプリに入れます。終わったら Ctrl-C で止める"
wait $srv
