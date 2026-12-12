# うたふ(day72)静的ホスティング化 — やること

決定(2026-12-11): 静的ホスティングで公開する(P54 の b + e)。見本曲は **Amazing Grace**(歌詞は 1779 年の賛美歌で、権利の問題がない)。
公開は、明朝 8:50 の `hundred_tidy_daily.sh` が `72/` を `72_<名前>/` に改名して push した時点で始まる(Pages は main 直下から配信)。
ファイルを直していいのは **今日(2026-12-11)だけ**。チェックは終わったら `[x]` にする。

## 前提(確認済み)

- hundred-challenge は PUBLIC。Pages は `https://kilphis.github.io/hundred-challenge/` で動いている
- 公開 URL は改名後の名前で決まる(`.../72_<名前>/`)。今日の時点では確定しない
- jsDelivr から wasm を読める(`https://cdn.jsdelivr.net/npm/@ruby/4.0-wasm-wasi@2.10.1/dist/ruby+stdlib.wasm` と `browser.umd.js`。`application/wasm`・CORS `*`)
- `fetch("/api/...")` は絶対パス。サブパス配信だとドメインの根元に飛んで 404 になる

## 今日やること(直すもの)

- [x] **1. .gitignore** に `songs/`・`cache/`・`wellerman_refs/` を足す(`songs/` には歌詞が入っているので、明朝の push の前に必ず)
- [x] **2. index.html の wasm 読み込み** — localhost / 127.0.0.1 なら `vendor/`、それ以外は jsDelivr(`@2.10.1` に固定)。静的な `<script src="vendor/browser.umd.js">` は、読み込み先を選んでから差し込む形に変える。jsDelivr 側には SRI(`integrity`)を付ける(`fetch` にも渡す)
- [x] **3. index.html の `window.lyr`** — 起動時に相対パス `api/songs` を1回だけ探して `HAS_SERVER` を決める。JSON が返れば server あり。無ければ `put`・`captions` は呼ばず、すぐ `{}` を返す。`songs` は見本曲(下の 5)を返す
- [x] **4. rb/main.rb の `got_candidates`** — server なしのとき字幕(v2)を試さず、「同期歌詞が見つかりませんでした。歌詞を貼って ② で手打ちしてください」と出す
- [x] **5. 見本曲 Amazing Grace**
  - [x] 5a. 動画: `EcMR19qSuho`(OpenTracks のフリー BGM「アメージング グレース」)に決定。(権利の面で、公式の歌唱動画か、埋め込みが許されている動画。**ユーザーが選ぶ**。動画 ID が要る)
  - [x] 5b. `samples/index.json` を作る(`{動画ID: 曲}` の形。`songs/` と同じ。歌詞は 1〜3 節ほど。記号は ⌒ ∨ ✱ を数個付けておく。`at` は **0**(利用者の保存が常に勝つ。`merge_songs` は `at` が新しい方を残すため))
  - [x] 5c. (見送り)OpenTracks 版は歌なしの BGM なので LRCLIB では取れない。取れなければ `nil` のまま(② で手打ちできる)
  - [x] 5d. `window.lyr.songs` が server なしのとき `samples/index.json` を返す(相対パス)。初めて開いた人に1曲見える
- [x] **6. 画面の注意書き** — 「このブラウザにだけ保存されます(履歴を消すと曲も消えます)」を1行足す
- [x] **7. README.md** — 公開版の説明: 保存は端末内、字幕取得は手元の `./run.sh` だけ、wasm は jsDelivr から読む、見本曲は Amazing Grace、の4点

- [x] **8. ホーム画面に入れられるようにする(PWA)** — `manifest.webmanifest`・`sw.js`・`icons/`・`tools/gen_icons.py`、`index.html` に設置ボタン(iOS は手順表示)。確認: `pwa.localhost` のサブパスで、SW 登録・写し作成・圏外リロードで起動(見本曲も出る)

やらないこと: `dist/` を作る方法・書き出し/取り込み(JSON)・`--develop` の公開(`serve.py` が差し込むだけなので静的配信では出ない)。

## 確認(同じ日のうちに、headless Chrome で。スクショは1ラウンド2枚まで)

- [x] 一時フォルダに `hundred-challenge/72_test/` の形で複製し、`python3 -m http.server` で配る(COOP/COEP なし、サブパス)
- [x] Ruby が起動し、wasm が jsDelivr から読めている
- [x] コンソールにエラーがない
- [x] 見本曲が1曲出る。記号をクリックして付け外しでき、リロードしても残る
- [x] ネットワークに `/api/...` へのリクエストが出ていない(最初の `api/songs` の1回は server 探し。404 で終わる)
- [x] 手元の `./run.sh`(localhost)では、これまでどおり `vendor/` で動く(`ruby rb/model_test.rb` も通す)

## 公開(明朝以降)

- [ ] 8:50 の tidy が改名して push する(`songs/` が入っていないことを `git show --stat` で確認)
- [ ] Pages のビルド(1〜2 分)を待ち、公開 URL を headless Chrome で開いて、上の確認をもう一度やる
- [ ] day72 の README / MOC に、プレイ用リンクが入っているか見る

## 残るリスク

- jsDelivr が落ちると起動しない(npm のバージョンは固定・不変なので、消えるリスクは小さい)
- LRCLIB の上限や CORS が変わると、自動探しが効かなくなる(手で打つ形に落ちる)
- 歌詞は利用者のブラウザの中だけにあり、リポジトリには入らない(見本曲の Amazing Grace を除く)
