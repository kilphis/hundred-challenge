# GDScript: ためて発射。引いている間はほとんど動かず、離すと飛んでいく
extends SceneTree

func _initialize() -> void:
	var x := 0.0
	var v := 0.0
	var charge := 0.0
	while true:
		var n := OS.read_string_from_stdin(256).strip_edges().split_floats(" ")
		if n.size() < 3:
			break
		var dt := n[2]
		if n[1] == 2:
			x = 0.0; v = 0.0; charge = 0.0
		elif n[1] == 1:
			x = n[0] * 0.15; charge = n[0]
		else:
			if charge > 0: v = charge * 2.4; charge = 0.0
			if v > 0: x += v * dt; v -= 2 * dt
			else: x -= x * minf(1, 6 * dt)
		print("%.5f" % x)
	quit()
