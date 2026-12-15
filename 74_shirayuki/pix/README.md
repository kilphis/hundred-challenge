# pix — しらゆきのドット絵のコマを Claude が作る仕組み

決めたこと(2026-12-15): 大きさは **34×96・12 色**(比較は [[70_hundred_challenge/74_shirayuki/pix/compare/index.html|compare/index.html]] の C)。
輪郭がうまく直らなければ A(105×300・32 色、今の部品 11 枚を置いて組む)に切り替える。
手本にした記事: pixelartlab「ドット絵アニメーションの作り方」。要点は、1px の差を意図して積むこと、止める部位と揺らす部位を分けること、コマ数より止める時間で見せること。
記事の要約は [[70_hundred_challenge/74_shirayuki/pix/article_dot_anime.md|article_dot_anime.md]]。見た目を手入れする前に必ず読む。

## ファイル

| ファイル | 中身 | 誰が書く |
|---|---|---|
| `palette.txt` | 文字 → 色(12 色)。`.` は透明 | 手 |
| `base.txt` | 立ち姿の文字の絵(1 文字 = 1 ドット、34×96) | 手(下書きは `base_auto.txt`) |
| `regions.txt` | 同じ大きさで、各ドットの部位(`parts.toml` の文字) | 手(下書きは `regions_auto.txt`) |
| `parts.toml` | 部位の名前、グループ(upper・tips・fixed・lag・feet・body)、検査の上限 | 手 |
| `anims/<名前>.toml` | アニメ = コマの一覧。コマごとに `hold`(止める長さ)と `ops`(base への操作) | 手 |
| `patches/<名前>.txt` | 貼る文字の絵。`.` = 触らない、`_` = 透明にする | 手 |
| `out/` | 確認用の GIF・検査画像・検査の文 | 道具 |
| `../game/anim/` | Godot が流すシート(横一列の PNG)と JSON(コマの大きさ・時間・足の位置) | 道具 |

## コマの操作(`ops`)

- `{ move = "upper", dy = -1 }` … 部位(グループ名か部位の文字)をずらす。空いた所は逆隣のドットを引き伸ばして埋める(`fill = "clear"` なら透明)
- `{ patch = "leg_a", x = 8, y = 60, region = "j" }` … 文字の絵を貼る。脚・腕のポーズを描き替えるときに使う
- `{ put = [[15, 12, "0"], [16, 12, "_"]], region = "e" }` … 数ドットだけ直す
- コマに `air = true` を付けると、足が地面に着いているかの検査を外す

## 道具

```sh
cd tools/pixkit
uv run --no-project --with pillow --with numpy bake.py idle            # 焼く+検査
uv run --no-project --with pillow --with numpy bake.py idle --ascii 2  # 2 コマ目を文字の絵で出す(列の番号つき)
uv run --no-project --with pillow --with numpy --with scipy ../pix_base.py   # base_auto.txt を作り直す(base.txt は上書きしない)
uv run --no-project --with pillow --with numpy regions_auto.py         # regions_auto.txt を作り直す
cd ../.. && ./run.sh pix   # Godot で流す。焼き直したら R で読み直す
```

検査(記事の決まり。結果は `out/<名前>_lint.txt`):
- `[体]` 隣のコマとの間で、体(顔)の動きが 1px を超えていないか
- `[先端]` 髪先・裾・手が、体に対して 1px を超えて動いていないか
- `[止める]` 目とシャツの裾が、体と同じだけ動いて形を変えていないか
- `[地面]` 足の裏が地面の行にあるか(`air` のコマは外す)
- `[色]` 色の表に無い文字・色数の上限、`[部位]` 部位が `?` のドット
- 最後のコマ → 最初のコマの継ぎ目も同じく調べる
- `[動き]` は検査ではなく、部位ごとの動きの一覧

`out/<名前>_check.png`: 上段はコマと基準線(緑 = 地面、橙 = 腰、青 = 目)、下段は前のコマを部位ごとの動きだけずらして重ねたうえで、形が変わったドット(黄)。

## Claude の手順

1. `anims/<名前>.toml` を書く。新しいポーズは、`--ascii` で元の行を見てから `patches/` に文字で描く
2. `bake.py` を流し、`[動き]` と検査の文を読む。画像(`_check.png`)は見るなら 1 回に 1 枚
3. 直して焼き直す。ユーザーには `./run.sh pix` → R で見てもらう
