# world_ground — 地面・木・岩・焚き火の台・たいまつ・テント

- 出力先: `93_himori/game/assets/sprites/` の `ground_*` `tree_*` `rock_*` `bush_*` `stump` `campbase_*` `torchpost` `tent` と、メモ。スクリプト `93_himori/game/tools/gen_world_ground.py`。
- **夜の野営地**(暗い草地。焚き火の光は光の層が足す)。ちびっこの画風(黒い輪郭 `0`・影 1 段)の、**ただし地面は輪郭なし**(タイルは輪郭を付けると格子が目立つ)。
- 作る(静止画。タイルは 16×16 で、同じ名前の違う番号を敷き詰めて継ぎ目が目立たないこと。`seam_error` で確かめる):
  - `ground_grass_1` `_2` `_3`(草。濃い緑 `i` `j` に少しだけ `k`)、`ground_dirt`(踏み固めた土 `d` `e`。焚き火のまわり用)、`ground_path`(踏み跡。土と草の境目つき)、`ground_flower`(草に小さな花 `r` `p` `b`)、`ground_mushroom`(草にきのこ)。
  - `tree_a`(32×48 針葉樹)`tree_b`(32×48 丸い広葉樹)`tree_dead`(32×44 枯れ木)、`stump`(切り株 16×12)、`bush`(茂み 20×14)、`rock_s`(12×10)`rock_l`(24×18)。
  - `campbase_unlit`(焚き火の台。石の輪 `3` `5` `8` と、組んだ薪 `d` `e` `f`、32×20。火は上に `fx/fire` を重ねる)、`campbase_embers`(熾火: 薪が黒く、赤い `m` `n` の点)。
  - `torchpost`(杭 8×24。上に `fx/fire/torch`(24×40)を重ねる位置を `meta` に)、`tent`(48×40、2 人用の小さなテント。入口が見える)。
- `world.meta.json`: ファイルごとに `w h foot_y`(木・岩・テントの足元)と、`collide`(円: 中心と半径)。木は幹の根元だけ。
- 出来上がり: `_sheet_world_ground.png`(タイルは 4×4 に敷いたものも 1 枚)。
