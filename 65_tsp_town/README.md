# day65 巡回セールスマンの街

ミニチュアの街(畑・池・木・家)を、セールスマンが巡回する。巡回路は4つのアルゴリズムから選んで、考えている途中を見ながら比べる。眺めるだけのアプリ。

- 技術: **D3.js + TypeScript**(Vite)。読み方は [[70_hundred_challenge/65_tsp_town/d3_ts_explainer.html|d3_ts_explainer.html]]
- 起動: `./run.sh`(http://localhost:8065/)、開発モードは `./run.sh --develop`、直しながらは `npm run dev`
- ビルド済みの本体(`index.html` + `assets/`)も git で追跡している。`index.html` をそのまま開いても、GitHub Pages でも動く(相対パスだけ・ファイル名固定・`file://` でも動くよう module でない script)。コードを直したら `npm run build` で作り直す。ソースの入口は `src/index.html`
- URL で初期値: `?seed=7&n=40&algo=aco&speed=6`

## アルゴリズム

| | 地図に見えるもの |
|---|---|
| 最近傍 + 2-opt | 近い家へ順に道が伸び、そのあと交差がほどける |
| 焼きなまし法 | 白い点線 = いまの道(悪くなる手も受け入れる)。小道 = これまでの最良 |
| 遺伝的アルゴリズム | 白い点線 = その世代の最良 |
| 蟻コロニー最適化 | 橙の線 = フェロモン(太く濃いほど多い) |

セールスマンはいつも「これまでの最良」の小道を歩き、道が変わったら向かっていた家から新しい道を続ける。

## ファイル

| ファイル | 中身 |
|---|---|
| `src/defs.ts` | 数値・色・文言(調整はここだけ) |
| `src/geo.ts` | 距離行列・巡回路の長さ・2-opt の一手・種つき乱数 |
| `src/algos/*.ts` | 4つのアルゴリズム。`function*` で1手ずつ `yield` |
| `src/town.ts` | 街の生成(ボロノイの畑・池・木・家) |
| `src/render.ts` | D3 で SVG に描く |
| `src/walker.ts` / `src/chart.ts` | セールスマン / 最良の長さの折れ線 |
| `src/main.ts` | パネルとフレームのループ |

## 確かめ

- `npm run check` … 9都市で総当たりの最短と比較、40・100都市で長さと時間
- `./shot.sh 名前 "クエリ"` … ウィンドウを開かずに撮る(`shots/`)
