# オタ芸モーションキャプチャ

YouTube のオタ芸動画から骨格を取り出し、腕の先に光の棒を持たせて軌跡を眺める(Python + RTMPose + Rerun)。

```sh
./run.sh          # 無いものだけ作って Rerun を開く
./run.sh --redo   # defs.py の区間を変えたとき(骨格の推定からやり直す。20秒の区間で約5分)
```

| 画面 | 中身 |
|---|---|
| video + skeleton | 元の動画に骨格と棒を重ねたもの |
| stage | 半円のステージにアイドル、その手前に紙人形のファン5人が一列。カメラは1台で、時間で切り替わる(客席の後ろから定点 → 高く遠くから回る → 低く近くで逆回り → ステージ側から定点、の繰り返し)。画面の順・長さ・距離・回る速さは `defs.py` の `SHOTS` |
| paper doll | 骨格の動きで踊る紙人形(day44 のキャラ)。棒と残像つき。ドラッグで回る |
| light trail | 黒背景の骨格と、棒の先の残像 |
| time as depth | 過去3秒を奥へ流した3D。ドラッグで回る |
| wrist speed | 手首の速さ(画素/秒) |

水色が踊る人の左手、ピンクが右手。下の再生バーで時間を行き来できる(スペースで停止)。画面の見出しが英語なのは、Rerun の画面で日本語が表示できないため。

- `defs.py` … 動画・区間・棒の長さ・残像の長さ・色
- `stick.py` … 棒の先端の決め方(ここを書き換えると軌跡が変わる)
- `pose.py` … 動画 → `out/pose.npz`(26関節)
- `show.py` … `out/pose.npz` → `out/mocap.rrd`
- `stage.py` … アイドルとファンの配置・アイドルの踊り。人数・間隔・列の曲がり・ステージの大きさ・ずれ・色は `defs.py` の `FANS` `FAN_GAP` `ROW_Z` `ROW_BEND` `STAGE_R` `FAN_LAG` `FAN_COLORS`。カメラは Pinhole(`stage/cam`)を毎コマ動かし、画面の `tracking_entity` で追う
- `trails.py` … 光の残像の作り方(show.py と stage.py で共有)
- `doll.py` … 紙人形の組み立て。キャラ(A/B)・重なり順・首の傾きは `defs.py`
- `make_parts.js` → `parts.json` … day44 の描画コードから部品の絵を書き出す。`A_back`/`B_back` は向こう向き(yaw=180)の頭・胴・スカートで、紙の裏に貼る(裏から見ると顔が反転して怖いため)(`node make_parts.js`。作り直すときだけ)
- `explainer.html` … RTMPose と Rerun の説明
- `mockups.html` … キャラ4案の比較(day44 の描画コードを読む。3D の表示は three.js を取りに行くのでネットが要る)

## 注意

- 動画は GinyuforcE「ヲタ芸講座『ロマンス』」(https://www.youtube.com/watch?v=IVw4-YYt0D4)の実演部分。手元で見るだけにして、`video/` と `out/` は git に入れない
- この動画の人はサイリウムを持っていない。棒は「ひじ → 手首」を伸ばした仮のもの
- 奥行きは取れていない(2D の推定)。3D の奥行きは時間
