# mon_slime_bat — 影スライム・コウモリ

- 出力先: `93_himori/game/assets/sprites/` の `slime_*` `bat_*`、`slime.meta.json` `bat.meta.json`。スクリプト `93_himori/game/tools/gen_mon_slime_bat.py`。
- **影スライム `slime`**(20×16): 夜の闇がかたまったような丸いスライム。色は紫 `t`・紺 `1` `2` `a`、輪郭 `0`、目は明るい `q`(黄)。ぷるぷる揺れる。コマ: `idle` 2 / `move`(ずるずる跳ねる)4 / `attack`(体当たりで伸びる、当たりは 2 コマ目)3 / `hurt` 2 / `die`(溶けて水たまりになる)4。
- **コウモリ `bat`**(24×20): 翼を広げた小さなコウモリ。紺 `1` `2`・紫 `t`・耳の内側 `r`・目 `n`(赤)。コマ: `idle`(ぶら下がり、2)/ `move`(羽ばたき 4、ここで上下に揺れる)/ `attack`(急降下してかすめる、当たりは 2 コマ目)3 / `hurt` 2 / `die`(墜ちる)4。影は絵に含めない(ゲームが地面に別の楕円を落とす)。
- 横向き(右向き)1 方向だけ。`foot_y` は 3(コウモリは飛ぶので、体の中心を `foot_y` の上に置き、`meta.json` に `"flying": true` と `"fly_height": 12`)。
- 画風はちびっこ(大きな頭・黒い輪郭・太め)。かわいくて少し怖い。
- 出来上がり: `_sheet_mon_slime_bat.png`。
