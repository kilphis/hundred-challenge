# day73 — X ゲート

x.com を開くと、ジト目の娘のいる**ゲートページ**に飛ばされる。そこで「目的」と「何分(5/10/15/30)」を答えると入れる。時間が切れたら開いているタブごとゲートへ戻され、**30分は入れない**(延長なし)。Chrome と Firefox の拡張。Gleam → JavaScript。

## ファイル構成

```
73/
├─ README.md  CLAUDE.md  proposals.md  okimochi.md  prompt.md  resume_*.md   文書(ルートに置く決まり)
├─ build.sh  check.sh  dev.sh  build_manifest.mjs      入口のコマンド(下の「作る・確かめる」)
├─ dev/                  セリフ編集ページ(lines_edit.sh / .py / .html)
├─ gleam.toml  manifest.toml  .gitignore               Gleam プロジェクトの設定
│
├─ src/            Gleam と JS の本体 ── 拡張の中身
│   ├─ gate_core.gleam        純粋な状態機械(待機/許可/締め出し・reconcile・request)
│   ├─ background.gleam       背景の配線(「やること」を chrome.* に流す)
│   ├─ gate.gleam  lines.gleam   ゲートページの配線 / セリフの読み込みと抽選
│   ├─ store.gleam  wire.gleam   保存する JSON(状態・ログ・振り返り)/ ゲート↔背景のメッセージ
│   ├─ target.gleam           to= の検査(オープンリダイレクト防止)
│   ├─ defs.gleam             数値・名前(30分・5/10/15/30・対象ドメイン・娘の髪服表情)
│   ├─ chrome.gleam  dom.gleam   JS への宣言(@external)
│   └─ ffi_chrome.mjs  ffi_dom.mjs  ffi_target.mjs  ffi_shim.mjs   JS 側(chrome.* を呼ぶのは ffi_chrome だけ / shim=拡張の外の仮の chrome)
├─ test/           gleeunit(状態機械・JSON・to の検査。36件)
├─ static/         拡張にそのまま入るもの: gate.html  gate.css(共通の骨組み)  gate.js  background.js  defs/lines.json(セリフ)
│   ├─ themes/a.css 〜 f.css   見た目6つ(夜の窓辺/紙とインク/ピクセルの小部屋/夕景タイポ/石壁の午後/壁に寄りかかる)。.page の data-theme で切替
│   ├─ theme.js                  選んだテーマを当てる(storage.local の "theme"。Gleam の外)
│   └─ options.html  options.css  options.js   設定ページ(見た目を選ぶ。見本は gate.html の .page を写して各テーマの CSS を当てる)
├─ check/          通しの確認(Python + Playwright): devpage_check.py(拡張の外)/ ext_check.py(本物の Chrome 拡張)
│
├─ art/            娘のドット絵(採用)── build.sh が dist に写す
│   ├─ dotp_engine.js  dotp_defs.js  dotp_char.js   仕組み / 数値(髪・服・表情・ポーズ・形 GEO)/ 描く順(drawGirl)
│   ├─ dotp.html          全組み合わせの一覧表示
│   └─ dotp_edit.html  dotp_edit.js   形(GEO)をマウスで直す編集パネル
├─ look/           見た目の比較ページ(ブラウザで開くだけ)
│   ├─ look_gate_compare.html   ゲートページの見た目 4案(P7。選んだあと static/ に反映する)
│   └─ archive/                不採用の比較ページ(P1〜P3)と、その旧エンジン dot_*.js
├─ ref/            参照画像(Gemini の設定画・生活の絵。娘の絵を描くときの元)
│
└─ build/  dist/   生成物(git に入れない)。dist/chrome・dist/firefox を拡張として読み込む。dist/test は自動確認用
```

- **置き場の決まり**: ルートは文書と入口のコマンドだけ。娘の絵は `art/`、見た目の比較は `look/`、画像の元は `ref/`。新しい比較ページは `look/` に、選ばれなかったものは `look/archive/` へ。
- `art/` の3つの `dotp_*.js` は classic script(`DP`・`drawGirl` が global)。`dotp.html`・`dotp_edit.html`・`look_gate_compare.html` と、拡張のゲートページがそのまま読む。

## 動き

```
x.com を開く ─(DNR が main_frame を横取り)→ gate.html?to=<元のURL>
  ├ 待機      → 娘 + 目的欄 + 分数ボタン → 「入る」→ 背景が横取りを外す → 元の URL へ
  ├ 許可中    → 横取りなし。バッジに残り分数(緑)
  └ 締め出し  → 娘 + 「あと N 分」(入力欄なし)。バッジに残り分数(赤)
許可が切れる → 締め出し(30分)+ 横取りを戻す + 開いている x.com のタブをゲートへ
```

## 作り

| ファイル | 役目 |
|---|---|
| `src/gate_core.gleam` | **純粋な状態機械**。`reconcile`(いまの時刻で辻褄を合わせる)と `request`(目的・分数を受ける)。副作用は「やること」のリスト(`SetRule`・`SetAlarm`・`KickTabs`・`Badge`)で返すだけ |
| `src/background.gleam` | 「やること」を chrome.* に流す配線。仕事は1つずつ(`chrome.serial`) |
| `src/gate.gleam` | ゲートページの配線(表情の抽選・セリフ・フォーム・残り時間) |
| `src/store.gleam` `wire.gleam` | 保存する状態・ゲート↔背景のメッセージの JSON |
| `src/target.gleam` | `to=` の検査。ブラウザの URL 解析で、対象ドメイン以外へ飛ばさない |
| `src/defs.gleam` | 数値・名前(締め出し30分、選べる分数、対象ドメイン、娘の髪・服・表情) |
| `src/ffi_*.mjs` `chrome.gleam` `dom.gleam` | JS との橋渡し。**chrome.\* を呼ぶのは `ffi_chrome.mjs` だけ**。拡張の外では `ffi_shim.mjs` の仮の chrome に替わる |
| `static/` | `gate.html` `gate.css` と入口 `gate.js` `background.js`、セリフ `defs/lines.json` |
| `art/dotp_engine.js` `dotp_defs.js` `dotp_char.js` | 娘のドット絵(白髪 / カーディガン。表情はジト目・あくび・にこ)。ゲートは `drawGirl` を canvas に描くだけ |

- 状態は `storage.local`(待機 / 許可{until,目的} / 締め出し{until})。service worker は眠るので、**起きるたび・アラームのたび・メッセージのたびに reconcile** を通す。ブラウザを閉じている間に切れた分もこれで直る(締め出しは「切れた瞬間」から30分)。
- 横取りは `declarativeNetRequest` の動的ルール1本(`requestDomains`、`main_frame` のみ、`regexSubstitution` で `gate.html?to=\1`)。許可中は外し、切れたら戻す。
- 目的と分数は `storage.local` の `log` に最大500件たまる(Obsidian への書き出しは作っていない)。
- **振り返り**: 許可が切れて締め出しになると、ゲートに「お疲れ様でした」のセリフ(`done`)と、「目的「…」は達成できましたか?」のテキスト欄が出る。打つと自動で保存され(打ち終わり0.7秒後・欄を離れたとき)、`log` の該当の回の `reflection` に入る。待機に戻っても未記入なら入口の上に出る(入るのは止めない)。書き終えた回は出ない。

## 作る・確かめる

```
./build.sh          # dist/chrome/ と dist/firefox/
./check.sh          # 一括確認(約1分半・画面なし): gleam test / ゲートページ / Chrome 拡張 / Firefox lint
./dev.sh            # 開発モード(下)
dev/lines_edit.sh   # セリフの一覧・編集・保存(http://127.0.0.1:8074/。static/defs/lines.json を直接書く。反映は ./build.sh と拡張の再読み込み)
gleam test          # 状態機械・JSON・to の検査(36件)
```

`check.sh` の Chrome 拡張の確認は、headless Chromium に `dist/test/`(偽ドメイン `fake-x.test` の権限つき)を読み込み、`--host-resolver-rules` でローカルサーバーへ向ける。**本物の x.com には繋がない**。時間は storage の `dev`(`{"minute_ms":1000,"domains":["fake-x.test"]}`)で 1分=1秒。

### 開発モード

`./dev.sh` → 拡張の外のふつうのタブでゲートページが開く(`_devkit/serve.py --develop`。操作の記録と右のメモ欄)。背景の中身も同じページの中で動くので、状態機械は本物がそのまま走る。URL のつまみ:

- `?mock=idle|open|locked|review` 状態と記録を作り直す(`review`=待機+前回の振り返りが未記入) / `?fast=1`(1分=1秒)・`?fast=0`
- `?to=<元のURL>` / 画面下の緑の行にバッジ・横取り・次の起床が出る
- 「入る」で本当に移動はせず、行き先を画面に出す

## 入れる(ユーザーがやること)

1. `./build.sh`
2. Chrome: `chrome://extensions` → デベロッパーモード → 「パッケージ化されていない拡張機能を読み込む」→ `dist/chrome/`。**「シークレット モードでの実行を許可」をオン**
3. Firefox: `about:debugging` → 「一時的なアドオン」→ `dist/firefox/manifest.json`(再起動で消える。常用は署名が要る)。「プライベートウィンドウで実行」をオン。動かないときは `about:addons` で権限を確認
4. 読み込めて、ゲートが出るのを見たら、`/etc/hosts` の x.com 3行(`127.0.0.1 x.com` など)を `sudo` でコメントアウトする。**外すまで許可しても 127.0.0.1 に行って開けない**。外すと、拡張を入れていないブラウザ(Safari など)は素通しになる

## セリフを書く

`static/defs/lines.json`(いまのは仮)。`waiting`=待機 / `open`=許可中にゲートを開いた / `shut`=締め出し中。`{n}` は残り分数。各段階で毎回ランダムに1つ選ばれる。直したら `./build.sh` → 拡張を再読み込み。

## 作っていないこと

- 拡張の無効化・アンインストールを防ぐ仕組み、Safari・スマホ
- ツールバーのアイコン画像(Chrome は既定の文字アイコン)
- ログの Obsidian への書き出し
- Firefox 実機での確認(manifest の lint までは通した。Android 向けの警告1件は対象外)
