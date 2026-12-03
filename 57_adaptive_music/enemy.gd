extends RefCounted
# 見回り → 見つけたら追う → 見失った場所まで行って見回りに戻る。

const Defs = preload("res://defs.gd")
var route: Array
var leg := 0
var pos: Vector2
var angle := 0.0
var chasing := false
var last_seen: Vector2


func _init(r: Array) -> void:
	route = r
	reset()


func reset() -> void:
	leg = 0
	chasing = false
	pos = center(route[0])


static func center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * Defs.TILE


func update(world, delta: float) -> void:
	if sees(world, world.player):
		chasing = true
		last_seen = world.player
	var goal: Vector2 = last_seen if chasing else center(route[leg])
	if pos.distance_to(goal) < 6.0:
		if chasing:
			chasing = false
		else:
			leg = (leg + 1) % route.size()
		return
	var step: Vector2 = world.next_point(pos, goal) - pos
	angle = lerp_angle(angle, step.angle(), 1.0 - exp(-7.0 * delta))
	var speed := Defs.CHASE_SPEED if chasing else Defs.PATROL_SPEED
	pos += step.limit_length(speed * delta)


func sees(world, p: Vector2) -> bool:
	var d := p - pos
	return d.length() < Defs.VIEW_RANGE and absf(angle_difference(angle, d.angle())) < Defs.VIEW_HALF \
		and world.ray(pos, d.angle(), d.length()) >= d.length()
