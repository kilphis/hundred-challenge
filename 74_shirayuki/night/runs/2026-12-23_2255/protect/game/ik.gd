## 2本骨の IK(逆運動学)。根元・行き先・2本の長さから、2本の骨の向き(角度)を出す。
## 座標は Skeleton2D の中(y は下向き)。bend = +1 で、曲がる関節が +x 側(体の前)に出る。


## 戻り値: [1本目の角度, 2本目の角度, 関節の位置]
static func two_bone(root: Vector2, target: Vector2, l1: float, l2: float, bend: float) -> Array:
	var v := target - root
	var d := clampf(v.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.01)
	var a := v.angle()
	# 余弦定理: 根元の角 b は、1本目と「根元→行き先」の間の角
	var c := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var t1 := a - bend * acos(c)
	var joint := root + Vector2.from_angle(t1) * l1
	var reach := root + v.normalized() * d  # 届かないときは、届くところまで
	return [t1, (reach - joint).angle(), joint]
