## 窓を出さずに歩きを数値で確かめる: godot --headless --path . --script check/walk_check.gd
## IK の誤差(足の裏が行き先に届いているか)と、地面にいる足が滑っていないかを出す。
extends SceneTree

func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var w = main.get_node("Player")
	w.force_axis = 1.0
	var max_err := 0.0
	var slide := {"near": [], "far": []}
	var last := {}
	for i in 240:
		await process_frame
		for s in ["near", "far"]:
			var sh: Bone2D = w.bone["shin_" + s]
			var x: Transform2D = w.sk(sh)
			var sole: Vector2 = x.origin + x.x.normalized() * sh.get_length()
			var err := sole.distance_to(w.targets[s])
			if i > 60: max_err = maxf(max_err, err)
			var world: Vector2 = w.skel.global_transform * sole
			var p := fmod(w.phase + (0.0 if s == "near" else 0.5), 1.0)
			if i > 90 and p > 0.05 and p < 0.45 and last.has(s):
				slide[s].append(absf(world.x - last[s].x))
			last[s] = world
	print("速さ ", w.speed, "  IK の最大誤差 ", max_err, " ドット")
	for s in slide:
		var a: Array = slide[s]
		print(s, " 地面にいる間の1フレームの横ずれ 最大 ", a.max() if a.size() else -1, "  (サンプル ", a.size(), ")")
	quit()
