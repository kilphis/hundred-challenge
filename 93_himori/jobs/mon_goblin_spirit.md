# mon_goblin_spirit — 盾ゴブリン・水の精

- 出力先: `93_himori/game/assets/sprites/` の `goblin_*` `spirit_*`、`goblin.meta.json` `spirit.meta.json`。スクリプト `93_himori/game/tools/gen_mon_goblin_spirit.py`。
- **盾ゴブリン `goblin`**(24×28、右向き): 緑 `j` `i` `k` の肌、尖った耳、木の盾 `e` `f`(鉄の縁 `3` `5`)を前に構え、短い棒を持つ。目 `q`。盾が体の前にあるので、シルエットで「前は硬い」と分かること。コマ: `idle` 2 / `move`(盾を構えて歩く)4 / `attack`(突き。当たりは 3 コマ目)4 / `hurt` 2 / `die` 4。盾の位置が前向きの判定になる(`meta.json` に `"shield": {"x":…, "y":…, "w":…, "h":…}`、絵の左上からの px)。
- **水の精 `spirit`**(24×32、右向き): 雫の形の体に目と小さな手、ふわふわ浮く(足は無く、下は尾のように細くなる)。色は水色 `4` `7` `v`・青緑 `u`・白 `b`、輪郭は青黒 `0`。コマ: `idle`(ゆれ)4 / `move`(浮いて進む)4 / `cast`(両手を上げ、水を呼ぶ。当たりは 3 コマ目)4 / `hurt` 2 / `die`(弾けて雫になる)4。`meta.json` に `"flying": true`。
- 画風はちびっこ。ゴブリンはずる賢く、精はおだやかな顔(敵だが憎めない)。
- 出来上がり: `_sheet_mon_goblin_spirit.png`。
