extends SceneTree
# 画面を出さずに確かめる: godot --headless --path . -s tools/check.gd
# 宝石と見回り先に道があるか・敵のそばで本当に音が変わるか(鳴った音を録って比べる)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	for row in g.Defs.MAP:
		assert(row.length() == g.Defs.MAP[0].length())
	var spots: Array = g.gems.map(func(p): return g.cell(p))
	for r in g.Defs.PATROLS:
		spots.append_array(r)
	for s in spots:
		if g.grid.is_point_solid(s) or g.grid.get_id_path(g.cell(g.home), s).is_empty():
			print("NG 道がない: ", s)
	for i in 600:       # 敵を10秒ぶん動かす
		for e in g.enemies:
			e.update(g, 1.0 / 60)
			if g.solid(e.pos): print("NG 敵が壁の中: ", e.pos)
	g.set_process(false)
	g.read_state()
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)
	for near in [0.0, 1.0]:
		g.state.near = near
		for i in 300: g.music.follow(g.state, 1.0 / 60)
		g.music.play()
		rec.set_recording_active(true)
		await create_timer(4.0).timeout
		rec.set_recording_active(false)
		var d: PackedByteArray = rec.get_recording().data
		var sum := 0.0
		for i in range(0, d.size() - 1, 2): sum += pow(d.decode_s16(i) / 32768.0, 2)
		print("near=%s  音量(RMS)=%.4f  levels=%s" % [near, sqrt(sum / (d.size() / 2.0)), g.music.levels])
	quit()
