package main

// 段差(下段0・中段1・上段2)。段の違うマスの間は崖で通れない。
// 坂のマスだけが、隣の1段上のマスとつながる。

import "core:math"

// マップの段の行を読み、坂がどちらへ上っているかを決める
load_levels :: proc(g: ^Game) {
	m := MAPS[g.map_idx]
	for y in 0 ..< MAP_H do for x in 0 ..< MAP_W {
		g.level[y][x] = 0
		row := m.levels[y]
		if x < len(row) && row[x] >= '0' && row[x] <= '9' do g.level[y][x] = row[x] - '0'
	}
	DIRS :: [4][2]int{{1, 0}, {-1, 0}, {0, 1}, {0, -1}}
	for y in 0 ..< MAP_H do for x in 0 ..< MAP_W {
		g.slope_dir[y][x] = {0, 0}
		if g.grid[y][x] != .Slope do continue
		for d in DIRS {
			nx, ny := x + d.x, y + d.y
			if in_map(nx, ny) && g.level[ny][nx] == g.level[y][x] + 1 {
				g.slope_dir[y][x] = {i8(d.x), i8(d.y)}
				break
			}
		}
	}
}

// 隣り合う2マス(上下左右)の間を通れるか
side_ok :: proc(g: ^Game, ax, ay, bx, by: int) -> bool {
	if !in_map(bx, by) || !TERRAIN[g.grid[by][bx]].passable do return false
	la, lb := int(g.level[ay][ax]), int(g.level[by][bx])
	if la == lb do return true
	if g.grid[ay][ax] == .Slope && lb == la + 1 do return true // 坂を上りきる
	if g.grid[by][bx] == .Slope && la == lb + 1 do return true // 上の段から坂へ下りる
	return false
}

// 隣り合う2マス(斜めも含む)の間を通れるか。斜めは両回りとも通れるときだけ。
tile_step_ok :: proc(g: ^Game, ax, ay, bx, by: int) -> bool {
	if ax == bx && ay == by do return in_map(bx, by) && TERRAIN[g.grid[by][bx]].passable
	if ax == bx || ay == by do return side_ok(g, ax, ay, bx, by)
	return(
		side_ok(g, ax, ay, bx, ay) &&
		side_ok(g, bx, ay, bx, by) &&
		side_ok(g, ax, ay, ax, by) &&
		side_ok(g, ax, by, bx, by) \
	)
}

// 点 a から点 b へまっすぐ動けるか(途中のマスの境目をすべて確かめる)
can_move :: proc(g: ^Game, a, b: V2) -> bool {
	n := int(max(abs(b.x - a.x), abs(b.y - a.y)) / 0.3) + 1
	px, py := tile_of(a)
	if !in_map(px, py) do return false
	for i in 1 ..= n {
		t := f32(i) / f32(n)
		qx, qy := tile_of(a + (b - a) * t)
		if qx == px && qy == py do continue
		if !tile_step_ok(g, px, py, qx, qy) do return false
		px, py = qx, qy
	}
	return true
}

// その点の高さ(段の単位)。坂の上では上る向きに 0→1 で増える。
height_at :: proc(g: ^Game, p: V2) -> f32 {
	x, y := tile_of(p)
	if !in_map(x, y) do return 0
	h := f32(g.level[y][x])
	if g.grid[y][x] == .Slope {
		fx, fy := p.x - math.floor(p.x), p.y - math.floor(p.y)
		switch g.slope_dir[y][x] {
		case {1, 0}: h += fx
		case {-1, 0}: h += 1 - fx
		case {0, 1}: h += fy
		case {0, -1}: h += 1 - fy
		}
	}
	return h
}

// 弓兵が高い所から撃つときの射程の伸び
level_range_bonus :: proc(g: ^Game, u: ^Unit, target: V2) -> f32 {
	if u.kind != .Archer do return 0
	return LEVEL_RANGE_BONUS * max(height_at(g, u.pos) - height_at(g, target), 0)
}
