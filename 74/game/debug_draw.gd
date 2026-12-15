## B キーで、骨(緑の線)・関節(赤)・足の行き先(黄の輪)を重ねて描く。
extends Node2D

@onready var walk := get_parent()


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	for b: Bone2D in walk.bone.values():
		var x: Transform2D = walk.sk(b)
		draw_line(x.origin, x.origin + x.x.normalized() * b.get_length(), Color(0, 0.85, 0.3), 1.0)
		draw_circle(x.origin, 1.5, Color(0.9, 0.15, 0.15))
	for p: Vector2 in walk.targets.values():
		draw_arc(p, 4.0, 0, TAU, 16, Color(1, 0.85, 0.1), 1.0)
