# Marginalia で本棚ページを直す

ページは静的(`index.html` + 同じフォルダの `books.sqlite`・`queries.sql`・`tda.json`・`vendor/`)なので、サーバー無しで Marginalia に開ける。
Marginalia は `page://` で兄弟ファイルをそのまま返す(`.wasm` は `application/wasm`)ので、DB も SQL も読み込める。

## 使い方

1. `mag index.html`(このフォルダで)。`--develop` や `./run.sh` は要らない。
2. 直したい所を選んで、種類を「修正案」にしてメモを書く(「こう直す」「この言い方は使わない」)。数字や表の行は ⌥+クリックで要素ごと指す。
3. Claude に「メモを見て直して」と言う。Claude は `mag notes fixes index.html` で未処理の修正案だけを読み、下の表のファイルを直す。

## どの表示がどのファイルか

| 画面で見える所 | 直すファイル |
|---|---|
| 自己紹介の一文 | `queries.sql` の `name: intro`(文は SQL が作る) |
| 背表紙の色・分野名・凡例 | `app.js` の `CLASSES` |
| SQL 実験場の問い・見出し・ヒント | `queries.sql` |
| 分野の名前(「数学」など) | `db/ndc.tsv` → `uv run db/build.py` で DB を作り直す |
| 輪・つながりの解説文 | `tda_view.js` |
| TDA の距離のつくり方・重み | `tda/analyze.py` → `uv run tda/analyze.py` |
| 色・余白・文字 | `style.css` |
| 見出し・小見出し・脚注 | `index.html` |

DB の中身(書名・貸出日)は `history.txt` が元。直接は直さない。
