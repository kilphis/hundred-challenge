# mon_goblin_spirit のメモ

- goblin: 24x28 右向き。idle 2 / move 4 / attack 4(当たり 3 コマ目、突きで体が 1px・棒が前へ) / hurt 2 / die 4(3 コマ目から仰向け)。`goblin.meta.json` の `shield` は idle 時の盾の矩形(絵の左上から px)。attack 3 コマ目は盾が +1px 前へ。前から来た剣は盾の矩形で防ぎ、後ろ・魔法は通す。die は盾が外れるので盾の判定なし。
- spirit: 24x32 右向き・浮遊(`flying: true`)。idle 4 / move 4 / cast 4(当たり 3 コマ目) / hurt 2 / die 4(3 コマ目は雫が散る、4 コマ目は水たまり=`splash` を重ねる)。尾の先は下から約 6 マス上。地面の影はゲーム側で足元(下から 3 マス)に別に置くこと。
- 両方とも黒い輪郭 `0` 1px・目は明るい色(ゴブリン q、精は白の反射 b)。暗い背景 #161b2f の上で見える。
