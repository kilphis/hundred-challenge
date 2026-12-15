# day74 しらゆきを歩かせる(Godot 4.7 の 2D 骨 + メッシュ + IK)

- 遊ぶ: `./run.sh`(←→ 歩く、Shift 走る、S スロー、B 骨を表示)
- 手直し: `./run.sh edit` → `rig.tscn` を開く。骨(Bone2D)の位置、メッシュ(Polygon2D)、ウェイトの塗りはエディタで直す
- 数値の確かめ(窓なし): `./run.sh check`(IK の誤差と、地面にいる足の滑り)

## 作り
- 手法の比べ: [[70_hundred_challenge/74/walk_methods.html|walk_methods.html]]、Gemini への頼み方: [[70_hundred_challenge/74/gemini_prompt.md|gemini_prompt.md]]
- `parts.jpeg`(部品シート)→ `tools/cut_parts.py` でマゼンタを抜き、ドット1粒=1画素に縮める → `game/parts/*.png`
- `tools/joints.json`(部品ごとの関節の位置)→ `tools/build_rig.py` で組み立てて `game/rig.tscn`(骨・メッシュ・ウェイト)を書き出す。**エディタでウェイトを塗ったあとは流し直さない**(上書きされる)
- `game/walk.gd`: 歩きの位相から足の行き先を決め、`ik.gd`(2本骨 IK)で脚の角度を出す。腕は振り子。調整値は `defs.gd`
- 画面は 800×450 に描いて整数倍に拡大(ドットの粒をそろえる)
