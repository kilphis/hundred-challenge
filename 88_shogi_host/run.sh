#!/bin/zsh
# 使い方: ./run.sh [--open] [--no-lan] [--no-tunnel] [--develop] [--port 8088]
#   既定: あなた(ホスト)は http://localhost:8088 で操作し、友人には
#         ・同じ Wi-Fi 用の URL(LAN)と ・インターネット用の https URL(Cloudflare Tunnel)の両方を渡せる。
#   --no-lan     自分のPCだけで待ち受ける(LAN の URL を出さない)
#   --no-tunnel  インターネット用の URL を作らない
#   --develop    開発モード(操作の記録・メモ欄)。記録の保存口が外に開かないよう、トンネルは自動で切る
# 友人が入る URL に載るのは、この将棋アプリのポートだけ。URL を知っていれば誰でも「友人」席・観戦で入れる(対局を作れるのはホストだけ)。
cd "${0:A:h}"
cargo build --release 2>&1 | grep -E "^(error|warning: unused)" -A5
[[ -x target/release/shogi_host ]] || { echo "ビルドに失敗しました"; exit 1; }
codesign -s - --force target/release/shogi_host 2>/dev/null   # 署名つきにして、ファイアウォールの許可を安定させる

args=(); lan=1; tunnel=1; port=8088
while (( $# )); do
  case $1 in
    --no-lan) lan=0 ;;
    --no-tunnel) tunnel=0 ;;
    --port) args+=("$1" "$2"); port=$2; shift ;;
    --develop) args+=("$1"); tunnel=0 ;;
    *) args+=("$1") ;;
  esac
  shift
done
(( lan )) && args+=(--lan)
command -v cloudflared >/dev/null || tunnel=0

if (( lan )); then
  fw=/usr/libexec/ApplicationFirewall/socketfilterfw
  bin=$PWD/target/release/shogi_host
  if [[ $($fw --getglobalstate) == *enabled* ]] && ! $fw --getappblocked "$bin" 2>&1 | grep -q "permitted"; then
    echo "⚠ ファイアウォールが入っていて、この実行ファイルが未許可です。同じ Wi-Fi の友人は入れません。次を実行してください:"
    echo "  sudo $fw --add $bin && sudo $fw --unblockapp $bin"
  fi
fi

if (( ! tunnel )); then exec target/release/shogi_host "${args[@]}"; fi

# トンネルを先に立て、出てきた URL をサーバーに渡す。終了するとき両方止める
log=$(mktemp)
cloudflared tunnel --no-autoupdate --url "http://localhost:$port" >"$log" 2>&1 &
cf=$!
trap 'kill $cf $srv 2>/dev/null; rm -f "$log"' EXIT INT TERM
url=""
for i in {1..40}; do
  url=$(grep -o 'https://[a-z0-9-]*\.trycloudflare\.com' "$log" | head -1)
  [[ -n $url ]] && break
  sleep 0.5
done
if [[ -z $url ]]; then echo "トンネルの URL が取れませんでした(LAN だけで続けます)"; else args+=(--public-url "$url"); fi
target/release/shogi_host "${args[@]}" &
srv=$!
wait $srv
