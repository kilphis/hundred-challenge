package main

// 道の計算。兵種ごとの「通りにくさ」(defs.odin の ROUTE_COST)で距離場を作り、それを下って進む。
// 盾は本陣ではなく、橋・坂のマス(choke)ごとの距離場を下る。

import "core:math"
import "core:math/linalg"

Field :: [MAP_H][MAP_W]f32
INF :: f32(1e9)

Choke :: struct {
	x, y:  int,
	field: Field, // このマスまでの距離
}

route_cost :: proc(g: ^Game, kind: Unit_Kind, x, y: int) -> f32 {
	return ROUTE_COST[kind][g.grid[y][x]] * math.pow(ROUTE_LEVEL_MULT[kind], f32(g.level[y][x]))
}

// d は目的地を0、それ以外を INF にしてから呼ぶ(ダイクストラ)
spread :: proc(g: ^Game, d: ^Field, kind: Unit_Kind) {
	done: [MAP_H][MAP_W]bool
	for {
		bx, by, best := -1, -1, INF
		for y in 0 ..< MAP_H do for x in 0 ..< MAP_W {
			if !done[y][x] && d[y][x] < best {bx, by, best = x, y, d[y][x]}
		}
		if bx < 0 do break
		done[by][bx] = true
		for dy in -1 ..= 1 do for dx in -1 ..= 1 {
			nx, ny := bx + dx, by + dy
			if (dx == 0 && dy == 0) || !in_map(nx, ny) do continue
			// 川・崖は通れない。斜めは両回りとも通れるときだけ
			if !tile_step_ok(g, nx, ny, bx, by) do continue
			step := (dx != 0 && dy != 0) ? f32(1.414) : f32(1)
			nd := best + step * route_cost(g, kind, nx, ny)
			if nd < d[ny][nx] do d[ny][nx] = nd
		}
	}
}

build_routes :: proc(g: ^Game) {
	for team in 0 ..< 2 do for kind in Unit_Kind {
		d := &g.dist[team][kind]
		goal := BASE_POS[1 - team]
		for y in 0 ..< MAP_H do for x in 0 ..< MAP_W {
			c := V2{f32(x) + 0.5, f32(y) + 0.5}
			d[y][x] = linalg.length(c - goal) <= BASE_RADIUS + 0.5 ? 0 : INF
		}
		spread(g, d, kind)
	}
	clear(&g.chokes)
	for y in 0 ..< MAP_H do for x in 0 ..< MAP_W {
		t := g.grid[y][x]
		if t != .Bridge && t != .Slope do continue
		append(&g.chokes, Choke{x = x, y = y})
		c := &g.chokes[len(g.chokes) - 1]
		for yy in 0 ..< MAP_H do for xx in 0 ..< MAP_W do c.field[yy][xx] = INF
		c.field[y][x] = 0
		spread(g, &c.field, .Shield)
	}
}

// 距離場で、今のマスより近い隣のマス
next_tile :: proc(g: ^Game, d: ^Field, x, y: int) -> ([2]int, bool) {
	if !in_map(x, y) do return {}, false
	best, out := d[y][x], [2]int{-1, -1}
	for dy in -1 ..= 1 do for dx in -1 ..= 1 {
		nx, ny := x + dx, y + dy
		if (dx == 0 && dy == 0) || !in_map(nx, ny) do continue
		if !tile_step_ok(g, x, y, nx, ny) do continue
		if d[ny][nx] < best {best, out = d[ny][nx], {nx, ny}}
	}
	return out, out.x >= 0
}

center :: proc(t: [2]int) -> V2 {return {f32(t.x) + 0.5, f32(t.y) + 0.5}}

// 相手本陣への向き(兵種ごとの道)
flow_dir :: proc(g: ^Game, u: ^Unit) -> V2 {
	d := &g.dist[u.team][u.kind]
	x, y := tile_of(u.pos)
	if in_map(x, y) && d[y][x] == 0 do return linalg.normalize0(BASE_POS[1 - u.team] - u.pos)
	t, ok := next_tile(g, d, x, y)
	if !ok do return {}
	return linalg.normalize0(center(t) - u.pos)
}

// 盾が向かう橋・坂: 召喚した場所から一番近く、味方の盾がまだ居ないところ
pick_choke :: proc(g: ^Game, team: int, p: V2) -> int {
	x, y := tile_of(p)
	if !in_map(x, y) do return -1
	best, bi := INF, -1
	for &c, i in g.chokes {
		taken := false
		for &v in g.units do if v.team == team && v.kind == .Shield && v.goal == i do taken = true
		if !taken && c.field[y][x] < best {best, bi = c.field[y][x], i}
	}
	return bi
}

shield_update :: proc(g: ^Game, u: ^Unit, dt: f32) {
	x, y := tile_of(u.pos)
	if u.goal >= 0 {
		c := &g.chokes[u.goal]
		if x == c.x && y == c.y {
			// 着いたらマスの真ん中で止まる
			to := center({c.x, c.y}) - u.pos
			if linalg.length(to) > 0.05 do move_unit(g, u, linalg.normalize0(to), dt)
			return
		}
		t, ok := next_tile(g, &c.field, x, y)
		if ok do move_unit(g, u, linalg.normalize0(center(t) - u.pos), dt)
		return
	}
	// 橋も坂もないマップ: 前に出て、敵が近づいたら止まる
	for &v in g.units {
		if v.team != u.team && linalg.length(v.pos - u.pos) < SHIELD_STOP do return
	}
	move_unit(g, u, flow_dir(g, u), dt)
}

// 召喚した場所から進む道(画面に線で出す用)
trace_path :: proc(g: ^Game, team: int, kind: Unit_Kind, p: V2) -> [dynamic]V2 {
	pts := make([dynamic]V2, context.temp_allocator)
	d := &g.dist[team][kind]
	if kind == .Shield {
		if gi := pick_choke(g, team, p); gi >= 0 do d = &g.chokes[gi].field
	}
	append(&pts, p)
	x, y := tile_of(p)
	for _ in 0 ..< 200 {
		if !in_map(x, y) || d[y][x] == 0 do break
		t, ok := next_tile(g, d, x, y)
		if !ok do break
		append(&pts, center(t))
		x, y = t.x, t.y
	}
	return pts
}
