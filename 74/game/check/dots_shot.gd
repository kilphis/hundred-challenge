## 窓を出さずに、ドット描きのコマを PNG に並べて書き出す:
## godot --headless --path . --script check/dots_shot.gd -- out.png
## 歩きを右向きで流し、段々が変わるたびに1コマ撮る(部品の絵を重ねるだけ。背景なし・4倍)。
extends SceneTree

const W := 150
const H := 210

func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "dots_shot.png"
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var w = main.get_node("Player")
	var dots = w.get_node("Dots")
	w.force_axis = 1.0
	var frames := []
	var last_phase := -1.0
	var t0 := Time.get_ticks_msec()
	for i in 600:
		await process_frame
		if w.speed > 80.0 and w.phase != last_phase and frames.size() < 12:
			last_phase = w.phase
			frames.append(compose(dots))
	print("コマ ", frames.size(), "  かかった時間 ", Time.get_ticks_msec() - t0, " ms")
	var sheet := Image.create(W * frames.size(), H, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.93, 0.9, 0.84))
	for k in frames.size():
		sheet.blend_rect(frames[k], Rect2i(0, 0, W, H), Vector2i(W * k, 0))
	sheet.resize(sheet.get_width() * 4, H * 4, Image.INTERPOLATE_NEAREST)
	sheet.save_png(out)
	print("書き出し ", out)
	quit()


## Dots の部品を、Player の中の座標で1枚に重ねる(足元が下から10ドット)
func compose(dots: Node2D) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for sp: Sprite2D in dots.get_children():
		var src: Image = sp.texture.get_image().duplicate()
		src.convert(Image.FORMAT_RGBA8)
		if sp.modulate != Color.WHITE:
			for y in src.get_height():
				for x in src.get_width():
					src.set_pixel(x, y, src.get_pixel(x, y) * sp.modulate)
		var at := Vector2i(sp.position + sp.offset) + Vector2i(W / 2, H - 10)
		img.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), at)
	return img
