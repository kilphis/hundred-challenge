# items_traps_ui — 薪・罠・HUD の絵

- 出力先: `93_himori/game/assets/sprites/` の `item_*` `trap_*` `ui_*` と、メモ。スクリプト `93_himori/game/tools/gen_items_traps_ui.py`。ちびっこの画風(黒い輪郭 `0`)。
- **薪**: `item_wood`(地面に落ちた薪 3 本、14×10)`item_wood_carry`(抱える薪の束、14×12。頭の上や胸の前に重ねる)`item_wood_glow`(光る薪。同じ絵の輪郭に `q` を足した 2 コマ・ゆっくり点滅、14×10、ループ)`item_log_big`(大きな丸太 20×10)。
- **罠 3 種**: `trap_spike`(棘の罠 16×16。`trap_spike_idle` 1 コマ=地面の下で少し見える / `trap_spike_pop` 4 コマ=飛び出して戻る)`trap_brazier`(火の台 16×20。金属の火皿。上に `fx/fire/flame_s` を重ねる)`trap_ward`(結界石 12×20。石に光る文字の溝 `v`。静止 + `trap_ward_glow` 2 コマの点滅)。
- **HUD 16×16**(輪郭あり、暗い背景に映える): `ui_fire`(火)`ui_wood`(薪)`ui_sword`(剣)`ui_staff`(杖)`ui_m_barrier`(結界)`ui_m_beam`(光線)`ui_m_heal`(回復)`ui_heart`(ハート)`ui_heart_empty`(空)`ui_star`(レベルの星)`ui_face_hero` `ui_face_mage`(顔のアイコン。`design/chars/A_hero.png` `A_mage.png` の頭を拡大してアイコンに)`ui_swap`(切り替えの矢印)。
- 出来上がり: `_sheet_items_traps_ui.png`。名前ごとの 1 行説明をメモに。
