# day62 今日のコイン

名前とパスワードでログインすると、1日1回(日本時間0時区切り)ガチャを引いてコインがもらえるサイト。全員の所持コインのランキングがあり、誰かが受け取ると開いている全員の画面で更新される。

- 技術: Elixir + Phoenix LiveView + SQLite(はじめての Elixir。読み方は [`elixir_explainer.html`](elixir_explainer.html))
- 効果音: `asset1204/sfx` から5つ(ドラムロール・等級ごとの音・エラー)を `coins/priv/static/sfx/` にコピー
- 開発モード: 共通の道具 `_devkit/`(この日に作った)。右にメモ欄、操作を `feedback/` に記録、`?replay=<id>` で再生

## 動かし方

```sh
cd 62_daily_coin && ./run.sh                    # http://localhost:4000/
./run.sh --develop                   # 開発モード(記録は feedback/<日時>.json。git には入れない)
./run.sh --develop --fresh           # DB を空にしてから
./deploy.sh --setup                  # Gigalixir(無料枠)に置く。初回だけ --setup(CLI・アプリ作成・秘密の移し替え)、以後は ./deploy.sh。Mac を閉じても動く
./run.sh --public                    # 本番モード + Cloudflare Tunnel で公開。URL と管理画面のパスワードを表示(DB は Neon の Postgres、接続文字列・秘密は coins/.secret)
uv run ../_devkit/capture.py http://localhost:4000/login feedback/<id>.json --notes shots/   # メモの瞬間を撮る
uv run ../_devkit/capture.py http://localhost:4000/login feedback/<id>.json --video shots/a.webm
```

デバッグ用ログイン: ログイン画面の名前の欄に `$$$` と入れて送ると、4桁の数字の名前と適当なパスワードでユーザーを作ってログインする(名前とパスワードは上に出る)。このユーザーはランキングにも、ほかの人の順位の数にも入らない(DB の `users.debug`)。

## 調整

`coins/lib/coins/defs.ex` だけ読めばよい。等級(名前・出やすさ・枚数・音)、時差、ランキングの人数、名前とパスワードの長さ。
いまは ノーマル 10枚 70% / レア 50枚 25% / スーパーレア 500枚 5%。

## 確かめたこと

- 2人登録して受け取り → ランキング・順位・履歴が出る(headless で撮影)
- 同じ人の2回目は `{:error, :already}` でコインも増えない(DB の一意索引)
- 1万回の抽選: ノーマル 7025 / レア 2502 / スーパーレア 473
- 記録を空の DB で再生 → 登録から受け取りまで同じ流れになり、メモの瞬間が撮れた(等級はサーバーの乱数なので変わる)
- 音は鳴らして聴いていない

## クラウドに置く(Gigalixir、`deploy.sh`)

- アプリは Gigalixir の無料枠(AWS us-west-2 = Oregon、0.5GB 1台)、DB は Neon のまま。URL は `https://<アプリ名>.gigalixirapp.com`(アプリ名は `62_daily_coin/.gigalixir-app`)。
- vault のリポジトリはそのまま push できないので、`coins/` を `~/.local/share/coins-gigalixir/` に写して、そこを専用の git にして push する。
- ビルドは Gigalixir の buildpack(elixir + releases、node なし)。版は `coins/.tool-versions`、tailwind・esbuild は `coins/elixir_buildpack.config` の `hook_post_compile` で `mix assets.deploy`。migrate は起動時に `Ecto.Migrator`。
- 秘密は Gigalixir の設定欄(`DATABASE_URL`・`ADMIN_PASSWORD`・`POOL_SIZE=2`)。`SECRET_KEY_BASE` は Gigalixir が自分で入れる。
- `GIGALIXIR_APP_NAME` があると `config/runtime.exs` がクラウド用に切り替わる(全部の口で待ち受け、`check_origin` は固定 URL、`server: true`)。
- Neon を眠らせるため、空き接続の ping は24時間ごと(`idle_interval`)。無料枠は **30日 deploy が無いと止まる**ので、月1回 `./deploy.sh`。

## 公開と監視(`--public`)

- 待ち受けは `127.0.0.1:4100` だけ。外からは cloudflared の一時 URL(`*.trycloudflare.com`、起動ごとに変わる)経由でしか来ない。
- 管理画面 `<URL>/admin`(名前 `admin`、パスワードは `coins/.secret` の `ADMIN_PASSWORD`)。Phoenix LiveDashboard に「ログ」タブを足してある(`lib/coins_web/logs_page.ex`)。最新1000行を新しい順に、右上の間隔で自動更新・検索欄で絞り込み。ログはメモリだけ(`lib/coins/log_buffer.ex`)なので再起動で消える。
- ログに出る出来事: リクエスト、ログイン(成否と送り元 IP)、新規登録、デバッグ用ユーザー作成、ガチャ(名前・等級・枚数)。
- `ADMIN_PASSWORD` が無い起動(ふつうの `./run.sh`)では `/admin` は 404。
- DB は開発・テストが SQLite(`coins_dev.db`)、本番(`--public`)が Neon の Postgres。切り替えは `config/prod.exs` の `:repo_adapter` と `lib/coins/repo.ex`。接続は `config/runtime.exs`(URL の `?sslmode=…` は外して `ssl: true`・`channel_binding: :require`・`prepare: :unnamed` を指定し直している)。
- `coins/.secret` の `DATABASE_URL` は `'…'` で囲む(URL の `&` でシェルの読み込みが止まるため)。
