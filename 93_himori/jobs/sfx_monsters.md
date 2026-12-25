# sfx_monsters — モンスターの声・足音・罠・薪・パーティの音

- 出力先: `93_himori/game/assets/sfx/mon_*.wav`(新しいフォルダ。`mkdir -p`)。スクリプト `93_himori/game/tools/gen_mon_sfx.py`。メモ `93_himori/game/assets/notes/sfx_monsters.md`(名前・長さ・何の音・鳴らす場面を表で)。
- 道具と手本: `asset1204/tools/synthlib.py`(読むだけ)、`asset1204/tools/gen_wolf_sfx.py`(声の作り方の手本)。**狼の音(`asset1204/sfx/wolf_*.wav`)は済み。作らない**。既存の `asset1204/sfx/*.wav`(剣・魔法・ヒットなど 114 個)も作り直さない。
- 作る(約 25 個。最大音量 0.8、ループは 0.5):
  - スライム: `mon_slime_move`(ぬちゃ)`mon_slime_hit`(ぷるん)`mon_slime_die`(ぱしゃっと溶ける)
  - コウモリ: `mon_bat_flap_loop`(羽ばたき、ループ 1 秒)`mon_bat_screech`(キィ)`mon_bat_die`
  - ゴブリン: `mon_goblin_grunt`(ぐぬ)`mon_goblin_laugh`(ひひひ)`mon_goblin_stab`(突き)`mon_goblin_die`
  - 水の精: `mon_spirit_voice`(ふわふわした声)`mon_spirit_splash`(水を浴びせる)`mon_spirit_die`(弾ける)
  - トロル: `mon_troll_roar`(咆哮 2.5 秒)`mon_troll_step`(ドスン、地面が揺れる低音)`mon_troll_windup`(棍棒を振りかぶる風)`mon_troll_slam`(叩きつけ、重い衝撃)`mon_troll_die`
  - 罠・薪: `mon_trap_spike`(棘が出る)`mon_trap_ward`(結界石が光る)`mon_wood_throw`(薪をくべる、ぱちぱち)`mon_wood_pick`(薪を拾う)`mon_fire_flare`(薪を入れて火が一気に上がる)
  - パーティ: `mon_party_swap`(勇者と魔法使いの切り替え)`mon_party_down`(倒れる)`mon_party_revive`
- 聴けないので、波形の長さ・音量・無音の混入・クリップ(割れ)を数値で検査し、報告に書く。
