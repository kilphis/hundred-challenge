## 焼いたコマ(anim/<名前>.png + .json、tools/pixkit/bake.py が作る)をコマ送りで流す。骨の計算は使わない。
## ←→ 移動(コマのアニメは今は待機だけ)、R 焼き直したシートを読み直す、1〜9 アニメの切り替え
extends Node2D

const SCALE := 3            # 1 ドットを画面の何ドットで描くか(整数)
const SPEED := 60.0         # 横に動く速さ(画面のドット/秒)
const ANIMS := ["idle"]     # 1〜9 キーの順

var sp := Sprite2D.new()
var info := {}
var name_now := "idle"
var frame := 0
var left := 0.0             # いまのコマの残り時間(秒)
var x := 400.0


func _ready() -> void:
	sp.centered = false
	sp.scale = Vector2(SCALE, SCALE)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sp)
	load_anim(name_now)


func load_anim(n: String) -> void:
	var base := ProjectSettings.globalize_path("res://anim/" + n)
	var img := Image.load_from_file(base + ".png")
	info = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	sp.texture = ImageTexture.create_from_image(img)
	sp.hframes = info.ms.size()
	sp.offset = -Vector2(info.feet[0], info.feet[1])
	name_now = n
	frame = 0
	left = info.ms[0] / 1000.0


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_R:
			load_anim(name_now)
		elif e.keycode >= KEY_1 and e.keycode <= KEY_9 and e.keycode - KEY_1 < ANIMS.size():
			load_anim(ANIMS[e.keycode - KEY_1])


func _process(delta: float) -> void:
	left -= delta
	while left <= 0.0:
		frame = (frame + 1) % info.ms.size()
		left += info.ms[frame] / 1000.0
	sp.frame = frame
	var ax := Input.get_axis("ui_left", "ui_right")
	x = clampf(x + ax * SPEED * delta, 60.0, 740.0)
	if ax != 0.0:
		sp.flip_h = ax < 0.0
	# 位置はドットの整数倍に丸める(1 ドット = SCALE 画素)
	position = Vector2(roundf(x / SCALE) * SCALE, 430)
