extends Node2D

const Defs = preload("res://defs.gd")
const Enemy = preload("res://enemy.gd")
const T = Defs.TILE

var grid := AStarGrid2D.new()
var home: Vector2
var player: Vector2
var gems: Array[Vector2] = []      # まだ置いてある宝石
var total := 0
var carried = null                 # 持っている宝石の元の場所(なければ null)
var enemies: Array = []
var state := {}
var message := ""
var message_time := 0.0
@onready var music = $Music
@onready var font: Font = ThemeDB.fallback_font


func _ready() -> void:
	grid.region = Rect2i(0, 0, Defs.MAP[0].length(), Defs.MAP.size())
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for y in Defs.MAP.size():
		for x in Defs.MAP[y].length():
			if Defs.MAP[y][x] == "#":
				grid.set_point_solid(Vector2i(x, y))
	for r in Defs.PATROLS:
		enemies.append(Enemy.new(r))
	restart()


func restart() -> void:
	gems.clear()
	carried = null
	for y in Defs.MAP.size():
		for x in Defs.MAP[y].length():
			match Defs.MAP[y][x]:
				"S": home = Enemy.center(Vector2i(x, y))
				"G": gems.append(Enemy.center(Vector2i(x, y)))
	total = gems.size()
	player = home
	for e in enemies:
		e.reset()


func _process(delta: float) -> void:
	message_time -= delta
	if not cleared():
		move_player(delta)
		for e in enemies:
			e.update(self, delta)
		handle_gems()
		if enemies.any(func(e): return e.pos.distance_to(player) < Defs.RADIUS * 2):
			caught()
	elif Input.is_key_pressed(KEY_ENTER):
		restart()
	read_state()
	music.follow(state, delta)
	queue_redraw()


func move_player(delta: float) -> void:
	var v := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var step := v * Defs.PLAYER_SPEED * delta
	if free_at(player + Vector2(step.x, 0)):
		player.x += step.x
	if free_at(player + Vector2(0, step.y)):
		player.y += step.y


func handle_gems() -> void:
	if carried == null:
		for g in gems:
			if g.distance_to(player) < 20.0:
				carried = g
				gems.erase(g)
				break
	elif home.distance_to(player) < 24.0:
		carried = null


func caught() -> void:
	if carried != null:
		gems.append(carried)
		carried = null
	player = home
	for e in enemies:
		e.reset()
	message = "捕まった。宝石は元の場所へ"
	message_time = 2.5


func cleared() -> bool:
	return gems.is_empty() and carried == null


# 音に渡す「いまの状況」。defs.gd の by はここの名前を指す。
func read_state() -> void:
	var dist := INF
	for e in enemies:
		dist = minf(dist, e.pos.distance_to(player))
	var left := gems.size() + (0 if carried == null else 1)
	state = {
		"always": 1.0,
		"near": 0.0 if cleared() else clampf(inverse_lerp(Defs.NEAR_ZERO, Defs.NEAR_FULL, minf(dist, 9999.0)), 0.0, 1.0),
		"chased": 1.0 if enemies.any(func(e): return e.chasing) else 0.0,
		"carrying": 0.0 if carried == null else 1.0,
		"delivered": float(total - left) / total,
	}


# ---- 地形 ----
func cell(p: Vector2) -> Vector2i:
	return Vector2i((p / T).floor())


func solid(p: Vector2) -> bool:
	return grid.is_point_solid(cell(p))


func free_at(p: Vector2) -> bool:
	var r := Defs.RADIUS
	return not (solid(p + Vector2(-r, -r)) or solid(p + Vector2(r, -r)) or solid(p + Vector2(-r, r)) or solid(p + Vector2(r, r)))


func next_point(from: Vector2, to: Vector2) -> Vector2:
	var path := grid.get_id_path(cell(from), cell(to))
	return Enemy.center(path[1]) if path.size() > 1 else to


func ray(from: Vector2, a: float, length: float) -> float:
	var d := 0.0
	while d < length:
		if solid(from + Vector2.from_angle(a) * d):
			return d
		d += 4.0
	return length


# ---- 描画 ----
func _draw() -> void:
	for y in Defs.MAP.size():
		for x in Defs.MAP[y].length():
			if Defs.MAP[y][x] == "#":
				draw_rect(Rect2(x * T, y * T, T, T), Color("2b3346"))
	draw_circle(home, 22, Color("3d6b57"))
	for e in enemies:
		var fan := PackedVector2Array([e.pos])
		for i in 25:
			var a: float = e.angle + lerpf(-Defs.VIEW_HALF, Defs.VIEW_HALF, i / 24.0)
			fan.append(e.pos + Vector2.from_angle(a) * maxf(ray(e.pos, a, Defs.VIEW_RANGE), 2.0))
		var c := Color("ff5a4f") if e.chasing else Color("e0b04a")
		for i in range(1, fan.size() - 1):
			draw_primitive([fan[0], fan[i], fan[i + 1]], [Color(c, 0.22), Color(c, 0.22), Color(c, 0.22)], [])
		draw_circle(e.pos, Defs.RADIUS, c)
	for g in gems:
		draw_gem(g)
	draw_circle(player, Defs.RADIUS, Color("dfe7f5"))
	if carried != null:
		draw_gem(player + Vector2(0, -18))
	draw_panel()


func draw_gem(p: Vector2) -> void:
	draw_colored_polygon([p + Vector2(0, -9), p + Vector2(8, 0), p + Vector2(0, 9), p + Vector2(-8, 0)], Color("5ad1e6"))


func draw_panel() -> void:
	var y := Defs.MAP.size() * T
	for i in Defs.PARTS.size():
		var x := 24 + i * 190
		draw_string(font, Vector2(x, y + 32), "%s (%s)" % [Defs.PARTS[i].label, Defs.PARTS[i].by], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("c3ccdc"))
		draw_rect(Rect2(x, y + 44, 160, 10), Color("2b3346"))
		draw_rect(Rect2(x, y + 44, 160 * music.levels[i], 10), Color("5ad1e6"))
	var left: int = gems.size() + (0 if carried == null else 1)
	draw_string(font, Vector2(800, y + 52), "運んだ宝石 %d / %d" % [total - left, total], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("dfe7f5"))
	var text := "全部運んだ。Enter でもう一度" if cleared() else (message if message_time > 0.0 else "")
	if text != "":
		draw_string(font, Vector2(0, 290), text, HORIZONTAL_ALIGNMENT_CENTER, 1024, 30, Color.WHITE)
