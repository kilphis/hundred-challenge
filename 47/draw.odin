package main

// 斜め見下ろし(ひし形タイル)の描画。ロジックはタイル座標、描くときだけ iso() で変換する。

import "core:math"
import "core:slice"
import rl "vendor:raylib"

// タイル座標 (x, y) と高さ h(px) → 画面座標。x は右上へ、y は右下へ伸びる。
iso :: proc(p: V2, h: f32 = 0) -> rl.Vector2 {
	return {ORIGIN_X + (p.x + p.y) * TILE_W / 2, ORIGIN_Y + (p.y - p.x) * TILE_H / 2 - h}
}

screen_to_tile :: proc(s: rl.Vector2) -> V2 {
	u := (s.x - ORIGIN_X) / (TILE_W / 2)
	v := (s.y - ORIGIN_Y) / (TILE_H / 2)
	return {(u - v) / 2, (u + v) / 2}
}

// 奥ほど小さい値(先に描く)
depth :: proc(p: V2) -> f32 {return p.y - p.x}

// raylib の三角形は画面上で反時計回りが必要なので、向きをそろえる
tri :: proc(a, b, c: rl.Vector2, col: rl.Color) {
	if (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x) > 0 do rl.DrawTriangle(a, c, b, col)
	else do rl.DrawTriangle(a, b, c, col)
}

quad :: proc(a, b, c, d: rl.Vector2, col: rl.Color) {
	tri(a, b, c, col)
	tri(a, c, d, col)
}

shade :: proc(c: rl.Color, k: f32) -> rl.Color {
	return {u8(min(f32(c.r) * k, 255)), u8(min(f32(c.g) * k, 255)), u8(min(f32(c.b) * k, 255)), c.a}
}

mix :: proc(a, b: rl.Color, t: f32) -> rl.Color {
	return {
		u8(f32(a.r) * (1 - t) + f32(b.r) * t),
		u8(f32(a.g) * (1 - t) + f32(b.g) * t),
		u8(f32(a.b) * (1 - t) + f32(b.b) * t),
		255,
	}
}

// その点を描く高さ(px): 段 + 坂 + 丘
tile_height :: proc(g: ^Game, p: V2) -> f32 {
	return height_at(g, p) * LEVEL_PX + (TERRAIN[terrain_at(g, p)].raised ? HILL_PX : 0)
}

// マスの四隅の高さ(px)。A=(x,y) B=(x+1,y) C=(x+1,y+1) D=(x,y+1)
corner_heights :: proc(g: ^Game, x, y: int) -> [4]f32 {
	h := f32(g.level[y][x]) * LEVEL_PX + (TERRAIN[g.grid[y][x]].raised ? HILL_PX : 0)
	c := [4]f32{h, h, h, h}
	if g.grid[y][x] == .Slope {
		switch g.slope_dir[y][x] {
		case {1, 0}: c[1] += LEVEL_PX; c[2] += LEVEL_PX
		case {-1, 0}: c[0] += LEVEL_PX; c[3] += LEVEL_PX
		case {0, 1}: c[2] += LEVEL_PX; c[3] += LEVEL_PX
		case {0, -1}: c[0] += LEVEL_PX; c[1] += LEVEL_PX
		}
	}
	return c
}

draw_tile :: proc(g: ^Game, x, y: int, now: f32) {
	t := g.grid[y][x]
	td := TERRAIN[t]
	fx, fy := f32(x), f32(y)
	ch := corner_heights(g, x, y)
	col := td.color
	if t == .Bridge do col = TERRAIN[.River].color
	// 自陣・敵陣は少しチーム色に寄せる
	if x < ZONE_W do col = mix(col, TEAM_COLOR[0], 0.12)
	if x >= MAP_W - ZONE_W do col = mix(col, TEAM_COLOR[1], 0.12)
	if (x + y) % 2 == 0 do col = shade(col, 1.04)

	a, b := iso({fx, fy}, ch[0]), iso({fx + 1, fy}, ch[1])
	c, d := iso({fx + 1, fy + 1}, ch[2]), iso({fx, fy + 1}, ch[3])
	if ch[0] + ch[2] + ch[3] > 0 {
		// 手前の2面を地面(高さ0)まで下ろす。段の崖は岩の色に寄せる
		a0, c0, d0 := iso({fx, fy}), iso({fx + 1, fy + 1}), iso({fx, fy + 1})
		wall := g.level[y][x] > 0 ? mix(col, CLIFF_COLOR, 0.6) : col
		quad(a0, d0, d, a, shade(wall, 0.70)) // 左下の側面
		quad(d0, c0, c, d, shade(wall, 0.55)) // 右下の側面
	}
	quad(a, b, c, d, col)

	switch t {
	case .River:
		// 流れのすじ
		k := f32(math.sin(f64(now * 2 + fy * 0.9 + fx * 0.3))) * 0.5 + 0.5
		p0, p1 := iso({fx + 0.3, fy + 0.2 + k * 0.5}), iso({fx + 0.7, fy + 0.2 + k * 0.5})
		rl.DrawLineEx(p0, p1, 1.5, {170, 210, 245, 120})
	case .Bridge:
		m := f32(0.12)
		quad(iso({fx, fy + m}), iso({fx + 1, fy + m}), iso({fx + 1, fy + 1 - m}), iso({fx, fy + 1 - m}), td.color)
		for i in 1 ..< 4 {
			s := fx + f32(i) * 0.25
			rl.DrawLineEx(iso({s, fy + m}), iso({s, fy + 1 - m}), 1, shade(td.color, 0.7))
		}
	case .Plain, .Hill, .Forest, .Slope:
	}
	if x == ZONE_W || x == MAP_W - ZONE_W {
		// 陣と戦場の境目
		rl.DrawLineEx(iso({fx, fy}, ch[0]), iso({fx, fy + 1}, ch[3]), 2, {255, 255, 255, 70})
	}
}

draw_tree :: proc(g: ^Game, p: V2) {
	s := iso(p, tile_height(g, p))
	rl.DrawEllipse(i32(s.x), i32(s.y), 9, 4, {0, 0, 0, 50})
	rl.DrawRectangleV({s.x - 1.5, s.y - 6}, {3, 6}, {90, 60, 40, 255})
	tri({s.x, s.y - 26}, {s.x - 9, s.y - 10}, {s.x + 9, s.y - 10}, {40, 100, 50, 255})
	tri({s.x, s.y - 32}, {s.x - 7, s.y - 18}, {s.x + 7, s.y - 18}, {52, 122, 60, 255})
}

draw_unit :: proc(g: ^Game, u: ^Unit) {
	s := iso(u.pos, tile_height(g, u.pos))
	col := TEAM_COLOR[u.team]
	if u.hit_t > 0 do col = rl.WHITE
	rl.DrawEllipse(i32(s.x), i32(s.y), 8, 4, {0, 0, 0, 70})
	switch u.kind {
	case .Infantry:
		rl.DrawRectangleV({s.x - 4, s.y - 12}, {8, 12}, col)
		rl.DrawRectangleV({s.x + 4, s.y - 16}, {2, 14}, {200, 200, 210, 255}) // 槍
		rl.DrawCircleV({s.x, s.y - 15}, 3.5, {240, 210, 180, 255})
	case .Archer:
		tri({s.x, s.y - 13}, {s.x - 5, s.y}, {s.x + 5, s.y}, col)
		rl.DrawCircleV({s.x, s.y - 15}, 3.5, {240, 210, 180, 255})
		rl.DrawRingLines({s.x + 5, s.y - 9}, 5, 5, -80, 80, 8, {120, 80, 40, 255}) // 弓
	case .Cavalry:
		rl.DrawEllipse(i32(s.x), i32(s.y - 6), 9, 5, {130, 90, 60, 255}) // 馬
		rl.DrawRectangleV({s.x - 3, s.y - 16}, {6, 9}, col)
		rl.DrawCircleV({s.x, s.y - 18}, 3, {240, 210, 180, 255})
	case .Shield:
		rl.DrawRectangleV({s.x - 4, s.y - 12}, {8, 12}, col)
		rl.DrawCircleV({s.x, s.y - 15}, 3.5, {240, 210, 180, 255})
		rl.DrawRectangleV({s.x - 9, s.y - 18}, {10, 17}, {150, 150, 160, 255}) // 大盾
		rl.DrawRectangleLinesEx({s.x - 9, s.y - 18, 10, 17}, 2, col)
	}
	hp := u.hp / UNIT_DEFS[u.kind].hp
	if hp < 1 {
		rl.DrawRectangleV({s.x - 8, s.y - 26}, {16, 3}, {0, 0, 0, 160})
		rl.DrawRectangleV({s.x - 8, s.y - 26}, {16 * hp, 3}, col)
	}
}

draw_base :: proc(b: ^Base, team: int) {
	col := TEAM_COLOR[team]
	if b.hit_t > 0 do col = mix(col, rl.WHITE, 0.6)
	H :: f32(34)
	ex, ey := f32(0.9), f32(1.2)
	p := b.pos
	a, bb := V2{p.x - ex, p.y - ey}, V2{p.x + ex, p.y - ey}
	c, d := V2{p.x + ex, p.y + ey}, V2{p.x - ex, p.y + ey}
	wall := rl.Color{200, 196, 186, 255}
	quad(iso(a), iso(d), iso(d, H), iso(a, H), shade(wall, 0.8))
	quad(iso(d), iso(c), iso(c, H), iso(d, H), shade(wall, 0.62))
	quad(iso(a, H), iso(bb, H), iso(c, H), iso(d, H), col)
	top := iso(p, H)
	tri({top.x, top.y - 22}, {top.x - 14, top.y + 2}, {top.x + 14, top.y + 2}, shade(col, 0.75))
	rl.DrawLineEx({top.x, top.y - 22}, {top.x, top.y - 40}, 2, {60, 50, 40, 255})
	tri({top.x, top.y - 40}, {top.x + 12, top.y - 35}, {top.x, top.y - 30}, col)
}

Item :: struct {
	z:    f32,
	kind: u8, // 0 木 1 ユニット 2 本陣
	idx:  int,
	p:    V2,
}

draw_world :: proc(g: ^Game, now: f32) {
	// タイル: 奥(y - x が小さい)から
	for k := -(MAP_W - 1); k <= MAP_H - 1; k += 1 {
		for x in 0 ..< MAP_W {
			y := x + k
			if y >= 0 && y < MAP_H do draw_tile(g, x, y, now)
		}
	}
	items := make([dynamic]Item, context.temp_allocator)
	for y in 0 ..< MAP_H do for x in 0 ..< MAP_W {
		if g.grid[y][x] != .Forest do continue
		for o in ([2]V2{{0.3, 0.35}, {0.7, 0.7}}) {
			p := V2{f32(x), f32(y)} + o
			append(&items, Item{depth(p), 0, 0, p})
		}
	}
	for &u, i in g.units {
		// 森の中の相手ユニットはプレイヤー(チーム0)から見えない
		if g.fog && u.team != 0 && TERRAIN[terrain_at(g, u.pos)].hides do continue
		append(&items, Item{depth(u.pos), 1, i, u.pos})
	}
	for &b, t in g.bases do append(&items, Item{depth(b.pos), 2, t, b.pos})
	slice.sort_by(items[:], proc(a, b: Item) -> bool {return a.z < b.z})
	for it in items {
		switch it.kind {
		case 0: draw_tree(g, it.p)
		case 1: draw_unit(g, &g.units[it.idx])
		case 2: draw_base(&g.bases[it.idx], it.idx)
		}
	}
	for a in g.arrows {
		p := a.from + (a.to - a.from) * a.t
		lift := f32(math.sin(f64(a.t) * math.PI)) * 18 + 10
		lift += tile_height(g, a.from) + (tile_height(g, a.to) - tile_height(g, a.from)) * a.t
		s := iso(p, lift)
		dir := iso(a.to) - iso(a.from)
		l := math.sqrt(dir.x * dir.x + dir.y * dir.y)
		if l > 0 do rl.DrawLineEx(s, s - dir / l * 7, 1.5, {60, 40, 20, 255})
	}
}

// 召喚した場所から進む道を線で出す
draw_path :: proc(g: ^Game, team: int, kind: Unit_Kind, p: V2) {
	pts := trace_path(g, team, kind, p)
	col := ROUTE_COLOR[kind]
	lift := 2 + f32(int(kind)) * 3 // 同じ道を通る兵種の線が重ならないよう、少しずつ上げる
	for i in 1 ..< len(pts) {
		a, b := pts[i - 1], pts[i]
		rl.DrawLineEx(iso(a, tile_height(g, a) + lift), iso(b, tile_height(g, b) + lift), 2.5, col)
	}
	if len(pts) > 1 {
		e := pts[len(pts) - 1]
		rl.DrawCircleV(iso(e, tile_height(g, e) + lift), 4, col)
	}
}
