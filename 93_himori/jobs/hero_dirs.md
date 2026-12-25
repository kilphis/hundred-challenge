# hero_dirs — 勇者・魔法使いの後ろ向き・横向き

前向きは済み(`93_himori/game/assets/sprites/hero_*.png` `mage_*.png`、18×26 と 18×28、`93_himori/game/tools/gen_anim.py`)。**それを読み、同じ人に見える後ろ・横を足す**。
- 出力先: `93_himori/game/assets/sprites/` の中の、名前が `hero_*_b` `hero_*_s` `mage_*_b` `mage_*_s` `mage_cast*` で始まる新しいファイルだけ(**既存の前向きのファイルは上書きしない**)。スクリプト: `93_himori/game/tools/gen_hero_dirs.py`。
- 作る: 勇者と魔法使いの両方に、`idle`(2)`walk`(4)`attack`(4)`hurt`(2)`ko`(3) を **`_b`(後ろ)と `_s`(横・右向き)**。魔法使いはさらに `cast`(4)を前向き(`mage_cast`)と横向き(`mage_cast_s`)。
- 前向きの `.json` の fps・コマ数・大きさをそろえる(前と同じ 18×26 / 18×28)。同じ色・同じ道具(勇者: 剣と盾 / 魔法使い: 杖と帽子)。横向きは、剣が前に出る・杖を前に構える。
- **attack の当たり**: 勇者の `attack_s` は 3 コマ目で剣が最も前に出る(`meta.json` の `hit_frame.attack = 3`)。
- メタ: `hero.meta.json` `mage.meta.json`(前向きの分も含め、`w h foot_y body_r hit_frame`)。`foot_y` は 3。
- 出来上がり: 3 方向のコマを並べた `_sheet_hero_dirs.png`(縦に動き、横に向き)。前向きの絵と並べて、同じ人に見えること。
