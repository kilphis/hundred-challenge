# day74 しらゆきを歩かせる(Godot 4.7 の 2D 骨 + メッシュ + IK)

- 遊ぶ: `./run.sh`(←→ 歩く、Shift 走る、S スロー、B 骨を表示、P ドット描き⇔なめらか)
- 手直し: `./run.sh edit` → `rig.tscn` を開く。骨(Bone2D)の位置、メッシュ(Polygon2D)、ウェイトの塗りはエディタで直す
- 数値の確かめ(窓なし): `./run.sh check`(IK の誤差と、地面にいる足の滑り)

## 作り
- 手法の比べ: [[70_hundred_challenge/74_shirayuki/walk_methods.html|walk_methods.html]]、Gemini への頼み方: [[70_hundred_challenge/74_shirayuki/gemini_prompt.md|gemini_prompt.md]]
- `parts.png`(部品シート)→ `tools/cut_parts.py` でマゼンタを抜き、ドット1粒=1画素に縮める → `game/parts/*.png`
- `tools/joints.json`(部品ごとの関節の位置)→ `tools/build_rig.py` で組み立てて `game/rig.tscn`(骨・メッシュ・ウェイト)を書き出す。**エディタでウェイトを塗ったあとは流し直さない**(上書きされる)
- `game/walk.gd`: 歩きの位相から足の行き先を決め、`ik.gd`(2本骨 IK)で脚の角度を出す。腕は振り子。調整値は `defs.gd`
- 画面は 800×450 に描いて整数倍に拡大(ドットの粒をそろえる)
- ドット描き(既定。P でメッシュのなめらか描きと切り替え): `game/dots.gd`。ドット絵を「画像」として曲げ・回し・なめらかに動かすと、粒がゆがみ輪郭が欠ける。そこで次の4つを守る
  - 部品は曲げない。主な骨1本に硬く付いていく
  - 回すときは角度を 32 段に丸め、RotSprite(Scale2x で8倍 → 回す → 1倍)で作った絵に差し替える(GPU では回さない)
  - 置く位置は整数のドットに丸める
  - 姿勢と体の位置は 10fps の段々で、同じ瞬間に進める(足が滑らない)。段数・コマ数は `defs.gd` の `ANGLE_STEPS`・`DOT_FPS`
  - 窓なしでコマを並べて見る: `cd game && godot --headless --path . --script check/dots_shot.gd -- out.png`
