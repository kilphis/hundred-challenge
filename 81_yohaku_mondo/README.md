# day81 余白問答 — どの HTML にも疑問を書き込み、サブスクの Claude に聞く専用ブラウザ(Tauri v2)

これまで HTML ごとに `html-comments.js` を読み込ませて作っていた「疑問を書き込める HTML」を、アプリにした。

- **どこに疑問を持ったか**: 本文の文字を選ぶ → 「？ 疑問を書く」 → 右に疑問と(任意で)自分の予想を書く。本文のその箇所に印が付く(黄=未回答、青=回答あり、緑=解決)
- **任意の HTML**: 元のファイルは書き換えない。アプリがページを配るときに注釈用の JS を差し込む
- **Claude に聞く**: 手元の `claude -p`(サブスクの Claude Code)を起動する。Claude は資料ファイルを読んで答え、答えは少しずつ流れて出る。追い質問は同じ会話(`--resume`)で続く
- **保存**: `notes/<ファイル名>_<ハッシュ>.json` と `.md`。md は Claude Code からもそのまま読める(以前は localStorage にあったので Claude が読めなかった)

![聞いたところ](shots/ui2.png)

## 実行

そのフォルダで:

```sh
./run.sh                      # 空の窓(見本・最近ひらいたものから選ぶ)
./run.sh ~/obVault/…/foo.html # その HTML を開いて起動
./run.sh --develop            # 開発モード(操作の記録とメモ欄。記録は feedback/)
./run.sh --selftest           # 窓を開かずに、差し込みと claude -p を確かめる
```

開き方は3つ: アドレス欄にパス(`~/…` 可)を入れて Enter / 「開く…」/ HTML ファイルを窓に落とす。
初回は Rust のビルドで数分かかる。

## 仕組み

| 場所 | 役目 |
|---|---|
| `app/src/page.rs` | `page://localhost/<絶対パス>` で手元のファイルを配る。HTML なら `</body>` の前に `annotate.js` を差し込む |
| `app/ui/annotate.js` | ページの中で動く。選択 → ボタン、印つけ(前後の文字で位置を探し直す)。画面とは `postMessage` |
| `app/ui/app.js` | 画面(アドレス欄・右の一覧・答えの描画) |
| `app/ui/defs.js` | **調整はここ**: モデル(既定 `sonnet`)・Claude への頼み方・文言 |
| `app/src/claude.rs` | `claude -p` を起動して答えを `claude` イベントで流す |
| `app/src/store.rs` | `notes/` への保存 |

`claude -p` の起動で決めたこと:
- cwd は vault の外の一時フォルダ、`--setting-sources project`。vault で起動すると、つぶやきの書き写し・自動 commit のフックが動くため
- `--allowedTools Read,Grep,Glob` と `--add-dir <HTML のフォルダ>` で、資料を読むことだけ許す
- プロンプトは stdin で渡す(`--add-dir` が後ろの引数を全部パスとして飲み込む)

Tauri の dialog プラグインは手元の rustc 1.92 より新しい版(1.94)を要求したので使わず、「開く…」は `osascript` の `choose file` で出している。

技術の解説: [tauri_explainer.html](tauri_explainer.html)

## まだのこと

- Web の URL(https://…)は開けない。手元のファイルだけ
- 数式(MathJax で描いた部分)の中は選べない。周りの文を選べば、Claude は資料の元の TeX を読む
- 複数のページをまたいだ一覧はない(ページごとに `notes/` の1ファイル)
