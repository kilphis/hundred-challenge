## メッシュ(Polygon2D)が骨を正しく指しているか: godot --headless --path . --script check/rig_check.gd
extends SceneTree

func _initialize() -> void:
	var rig: Node = load("res://rig.tscn").instantiate()
	root.add_child(rig)
	var skel: Node = rig.get_node("Skeleton2D")
	var bad := 0
	for p: Polygon2D in rig.get_node("Parts").get_children():
		var sk := p.get_node_or_null(p.skeleton)
		var n := p.get_bone_count()
		var names := []
		for i in n:
			var b := skel.get_node_or_null(p.get_bone_path(i))
			if b == null or sk != skel: bad += 1
			names.append(p.get_bone_path(i).get_name(p.get_bone_path(i).get_name_count() - 1))
			if p.get_bone_weights(i).size() != p.polygon.size(): bad += 1
		print(p.name, " 頂点 ", p.polygon.size(), " 三角形 ", p.polygons.size(), " 骨 ", names)
	print("おかしい所 ", bad)
	quit()
