#!/bin/zsh
# rec <日> … その日のアプリを起動し、出てきたウィンドウだけを録画する(アプリの音も入る)
#   rec 67                 67/ か 67_* を起動して録画 → <日>/shots/rec_日付_時刻.mov
#   rec                    いまいる日のフォルダ
#   rec 62 --url http://localhost:4000/   ブラウザを自分で開かないサーバー型(Chrome の専用窓で開いて撮る)
#   rec 67 -- ./run.sh --foo               起動コマンドを指定する
#   rec 67 --no-audio / --fps 30 / --timeout 600 / --out 好きな名前.mov
#   rec 67 --dry          起動コマンドを見るだけ(起動しない)
# 止める: アプリのウィンドウを閉じる / Ctrl-C(どちらでもアプリごと止まる)
# 日が見つからないときは sox の rec にそのまま渡す(rec out.wav などは今までどおり)
HC=${0:A:h:h:h}
REC=${0:A:h}
SOX=/opt/homebrew/bin/rec

# --- 日のフォルダを決める ---
day=
if [[ $# -eq 0 || $1 == -* ]]; then
  [[ $PWD/ == $HC/[0-9]*/* ]] && day=$HC/${${PWD#$HC/}%%/*}
else
  if [[ -d $HC/$1 ]]; then day=$HC/$1
  elif [[ -d $1 ]]; then day=${1:A}
  else m=( $HC/${1}_*(N/) ); (( $#m == 1 )) && day=$m[1]
  fi
  [[ -n $day ]] && shift
fi
[[ -z $day ]] && exec $SOX "$@"

# --- オプション ---
url= out= dry= opts=() cmd=()
while (( $# )); do
  case $1 in
    --url) url=$2; shift 2 ;;
    --out) out=$2; shift 2 ;;
    --fps|--timeout) opts+=($1 $2); shift 2 ;;
    --no-audio) opts+=($1); shift ;;
    --dry) dry=1; shift ;;
    --) shift; cmd=("$@"); break ;;
    *) print -u2 "rec: 知らない引数 $1"; exit 2 ;;
  esac
done

# --- 起動のしかたを見分ける ---
cd $day || exit 1
name=${day:t}
num=${name%%_*}
export DEVKIT_APP_WINDOW=1   # serve.py --open が既定のブラウザのタブでなく Chrome の専用窓で開く
if (( ! $#cmd )); then
  if [[ -x run.sh ]]; then
    cmd=(./run.sh)
    # 自分ではブラウザを開かない run.sh(サーバーだけ立てる: day62 / --open を付けたときだけ開く: day90)は、
    # 冒頭のコメントの URL を専用の窓で開く。開かないと、撮る窓が出ないまま待ち続ける
    if [[ -z $url ]] && { ! grep -q -- '--open' run.sh || grep -qE '^[[:space:]]*--open\)' run.sh; }; then
      url=$(sed -n 1,15p run.sh | grep -oE -m1 'http://localhost:[0-9]+(/[A-Za-z0-9_./?=&%-]*)?' | head -1)
    fi
  elif [[ -f main.lua ]]; then
    love=/Applications/love.app/Contents/MacOS/love
    [[ -x $love ]] || love=~/Applications/love.app/Contents/MacOS/love
    cmd=($love .)
  elif [[ -f Cargo.toml ]]; then cmd=(cargo run --release)
  elif [[ -f Package.swift ]]; then cmd=(swift run)
  elif [[ -f go.mod ]]; then cmd=(go run .)
  elif [[ -f pubspec.yaml ]]; then cmd=(flutter run -d macos)
  elif [[ -f index.html ]]; then
    cmd=(uv run --no-project $HC/_devkit/serve.py . --port 87${(l:2::0:)$(( ${num:-0} % 100 ))} --app $num --open)
  else
    py=( *.py(N) ); py=( ${py:#defs.py} )
    if (( $#py == 1 )); then cmd=(uv run $py[1])
    else
      print -u2 "rec: $name の起動のしかたが分かりません。run.sh を置くか、rec $num -- 起動コマンド で指定してください"
      exit 1
    fi
  fi
fi
[[ -n $url ]] && cmd=($REC/urlwrap.sh $url $cmd)
if [[ -n $dry ]]; then print "$name: ${(j: :)cmd}"; exit 0; fi

# --- 録画の道具をビルド(初回とソースを直したときだけ) ---
bin=$REC/screc
if [[ ! -x $bin || $REC/screc.swift -nt $bin ]]; then
  print -u2 "screc をビルドしています…"
  swiftc -O -swift-version 5 -parse-as-library -o $bin $REC/screc.swift || exit 1
fi

[[ -z $out ]] && out=$day/shots/rec_$(date +%Y-%m-%d_%H%M%S).mov
[[ $out != /* ]] && out=$day/$out
print -u2 "rec: $name を起動 → ${(j: :)cmd}"
exec $bin --out $out $opts -- $cmd
