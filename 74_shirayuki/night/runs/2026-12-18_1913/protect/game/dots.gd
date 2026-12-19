## ドット絵の決まりを守って、しらゆきを描く(P で切り替え)。
## - 部品は曲げない。主な骨1本に硬く付いていく(メッシュの変形を使わない)
## - 回すときは GPU で回さず、角度を D.ANGLE_STEPS 段に丸めた絵を先に作る(RotSprite:
##   Scale2x で8倍に拡げてから回して1倍に戻す。輪郭の粒が欠けたり二重になったりしにくい)
## - 置く位置は整数のドットに丸める。更新は walk.gd が D.DOT_FPS の段々で呼ぶ
extends Node2D

const D := preload("res://defs.gd")

var skel: Skeleton2D
var items := []  # 部品ごと: {sprite, bone, img, pivot, rest_angle, cache}


func setup(rig: Node2D) -> void:
	skel = rig.get_node("Skeleton2D")
	for poly in rig.get_node("Parts").get_children():
		var b: Bone2D = skel.get_node(poly.get_bone_path(0))  # 先頭 = その部品の主な骨
		var rest := chain(b, true)
		var img: Image = poly.texture.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var sp := Sprite2D.new()
		sp.centered = false
		sp.modulate = poly.modulate
		add_child(sp)
		items.append({
			"sprite": sp, "bone": b, "img": img,
			# 骨の付け根が、部品の絵のどのドットの角にあたるか
			"pivot": Vector2i((rest.origin - poly.polygon[0] - poly.position).round()),
			"rest_angle": rest.get_rotation(),
			"cache": {},
		})


## 骨の、Shirayuki の中での変換(rest = true なら立ち姿)
func chain(b: Node, rest: bool) -> Transform2D:
	var t := Transform2D.IDENTITY
	var n := b
	while n is Bone2D:
		t = (n.rest if rest else n.transform) * t
		n = n.get_parent()
	return skel.transform * t


## いまの骨の姿勢に合わせて、部品の絵と位置を置き直す
func refresh() -> void:
	for it in items:
		var cur := chain(it.bone, false)
		var k := posmod(roundi((cur.get_rotation() - it.rest_angle) / (TAU / D.ANGLE_STEPS)), D.ANGLE_STEPS)
		if not it.cache.has(k):
			it.cache[k] = rotated(it, k)
		var e: Array = it.cache[k]
		it.sprite.texture = e[0]
		it.sprite.offset = -Vector2(e[1])
		it.sprite.position = cur.origin.round()


## 角度 k 段目の絵と、その絵の中での付け根の位置
func rotated(it: Dictionary, k: int) -> Array:
	var src: Image = it.img
	var pv: Vector2i = it.pivot
	if k == 0:
		return [ImageTexture.create_from_image(src), pv]
	if not it.has("big"):
		it.big = scale2x(scale2x(scale2x(src)))
	var big: Image = it.big
	var a := TAU * k / D.ANGLE_STEPS
	var r := Transform2D(a, Vector2.ZERO)
	var lo := Vector2(INF, INF)
	var hi := -lo
	for c: Vector2 in [Vector2.ZERO, Vector2(src.get_width(), 0), Vector2(src.get_size()), Vector2(0, src.get_height())]:
		var q := r * (c - Vector2(pv))
		lo = lo.min(q)
		hi = hi.max(q)
	lo = lo.floor()
	hi = hi.ceil()
	var w := int(hi.x - lo.x)
	var h := int(hi.y - lo.y)
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var inv := r.affine_inverse()
	var bw := big.get_width()
	var bh := big.get_height()
	for j in h:
		for i in w:
			# 出力の1ドットの中心を、元の絵の8倍の座標へ戻して1点だけ拾う
			var s := (inv * (Vector2(i + 0.5, j + 0.5) + lo) + Vector2(pv)) * 8.0
			var x := int(floor(s.x))
			var y := int(floor(s.y))
			if x >= 0 and y >= 0 and x < bw and y < bh:
				out.set_pixel(i, j, big.get_pixel(x, y))
	return [ImageTexture.create_from_image(out), Vector2i(-lo)]


## Scale2x(EPX): 1ドットを2×2にし、斜めの線は角を埋めてなめらかな段々のまま拡げる
static func scale2x(src: Image) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var out := Image.create(w * 2, h * 2, false, Image.FORMAT_RGBA8)
	var px := func(x: int, y: int) -> Color:
		var c := src.get_pixel(clampi(x, 0, w - 1), clampi(y, 0, h - 1))
		return c if c.a > 0.0 else Color(0, 0, 0, 0)  # 透明は1色にそろえる
	for y in h:
		for x in w:
			var e: Color = px.call(x, y)
			var b: Color = px.call(x, y - 1)
			var d: Color = px.call(x - 1, y)
			var f: Color = px.call(x + 1, y)
			var hh: Color = px.call(x, y + 1)
			var e0 := e
			var e1 := e
			var e2 := e
			var e3 := e
			if b != hh and d != f:
				if d == b: e0 = d
				if b == f: e1 = f
				if d == hh: e2 = d
				if hh == f: e3 = f
			out.set_pixel(2 * x, 2 * y, e0)
			out.set_pixel(2 * x + 1, 2 * y, e1)
			out.set_pixel(2 * x, 2 * y + 1, e2)
			out.set_pixel(2 * x + 1, 2 * y + 1, e3)
	return out
