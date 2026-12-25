# hero_dirs メモ(勇者・魔法使いの後ろ・横。生成: game/tools/gen_hero_dirs.py)
- hero_{idle,walk,attack,hurt,ko}_b / _s: 18×26。idle 2(fps2)・walk 4(8)・attack 4(10)・hurt 2(6)・ko 3(4)。attack_s は 3 コマ目(1 始まり)で剣が最も前。`_s` は右向き、左は反転。
- mage_{idle,walk,attack,hurt,ko}_b / _s: 18×28。attack は 前と同じ 4 コマ(杖を掲げる→光→光→下ろす)。
- mage_cast(前)・mage_cast_s(横): 18×28、4 コマ fps8。3 コマ目で光が最大、4 コマ目が弾ける。cast_b は無し。
- hero.meta.json / mage.meta.json: w h foot_y=3 body_r=5 hit_frame(1 始まり)。
- 注意: 前向きの idle は 4 コマ・ko は 2 コマ。_b/_s はジョブの指定どおり idle 2・ko 3(fps は idle を 2 にして周期 1 秒をそろえた)。
- 後ろ向きは盾=画面右・剣=画面左(前の左右反転)。横向きの盾は向こう側の背に覗く。
- ko の 3 コマ目は座り込み(幅 16 に収まらないので横倒しにはしていない)。剣/杖が地面に落ちる。
- 後ろ向きの attack(slash)は剣が体の向こう側なので、画面には先端と風切りしか見えない。
