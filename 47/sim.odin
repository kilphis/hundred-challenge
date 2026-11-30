package main

// 試合の中身: マップ読み込み・経路(距離場)・ユニットの進軍と攻撃・CPU。

import "core:math"
import "core:math/linalg"
import "core:math/rand"

V2 :: [2]f32

Unit :: struct {
	kind:  Unit_Kind,
	team:  int,
	pos:   V2,
	hp:    f32,
	cd:    f32, // 次に攻撃できるまで(秒)
	hit_t: f32, // 被弾の光(秒)
	goal:  int, // 盾が向かう橋・坂(g.chokes の番号。-1 = なし)
}

Arrow :: struct {
	from, to: V2,
	t:        f32, // 0→1 で飛ぶ(見た目だけ。ダメージは撃った瞬間)
}

Base :: struct {
	pos:   V2,
	hp:    f32,
	hit_t: f32,
}

Game :: struct {
	grid:       [MAP_H][MAP_W]Terrain,
	level:      [MAP_H][MAP_W]u8, // 段(terrain.odin)
	slope_dir:  [MAP_H][MAP_W][2]i8, // 坂が上っている向き
	dist:       [2][Unit_Kind]Field, // dist[t][兵種] = 相手本陣までの通りにくさ(route.odin)
	chokes:     [dynamic]Choke, // 橋・坂のマス
	units:      [dynamic]Unit,
	arrows:     [dynamic]Arrow,
	bases:      [2]Base,
	elixir:     [2]f32,
	cpu_next:   [2]Unit_Kind,
	time:       f32, // 残り時間
	over:       bool,
	winner:     int, // -1 = 引き分け
	cpu_vs_cpu: bool,
	map_idx:    int, // MAPS の何番目
	fog:        bool,
}

game_reset :: proc(g: ^Game, cpu_vs_cpu: bool) {
	clear(&g.units)
	clear(&g.arrows)
	for y in 0 ..< MAP_H {
		row := MAPS[g.map_idx].rows[y]
		for x in 0 ..< MAP_W {
			g.grid[y][x] = .Plain
			for t in Terrain {
				if TERRAIN[t].ch == row[x] do g.grid[y][x] = t
			}
		}
	}
	for t in 0 ..< 2 {
		g.bases[t] = {BASE_POS[t], BASE_HP, 0}
		g.elixir[t] = ELIXIR_START
		g.cpu_next[t] = cpu_pick()
	}
	load_levels(g)
	build_routes(g)
	g.time = MATCH_TIME
	g.over = false
	g.winner = -1
	g.cpu_vs_cpu = cpu_vs_cpu
	g.fog = !cpu_vs_cpu
}

in_map :: proc(x, y: int) -> bool {return x >= 0 && y >= 0 && x < MAP_W && y < MAP_H}

tile_of :: proc(p: V2) -> (int, int) {return int(math.floor(p.x)), int(math.floor(p.y))}

terrain_at :: proc(g: ^Game, p: V2) -> Terrain {
	x, y := tile_of(p)
	if !in_map(x, y) do return .River // 外は通れない扱い
	return g.grid[y][x]
}

passable :: proc(g: ^Game, p: V2) -> bool {return TERRAIN[terrain_at(g, p)].passable}

// 2点の間に川や崖がないか(歩兵が直接寄れるか)
line_clear :: proc(g: ^Game, a, b: V2) -> bool {
	return can_move(g, a, b)
}

move_unit :: proc(g: ^Game, u: ^Unit, dir: V2, dt: f32) {
	def := UNIT_DEFS[u.kind]
	t := terrain_at(g, u.pos)
	sp := def.speed * TERRAIN[t].speed * (t == .Forest ? def.forest_mult : 1)
	step := dir * sp * dt
	if can_move(g, u.pos, u.pos + step) do u.pos += step
	else if can_move(g, u.pos, u.pos + {step.x, 0}) do u.pos.x += step.x
	else if can_move(g, u.pos, u.pos + {0, step.y}) do u.pos.y += step.y
}

update_unit :: proc(g: ^Game, i: int, dt: f32) {
	u := &g.units[i]
	def := UNIT_DEFS[u.kind]
	here := terrain_at(g, u.pos)
	u.cd = max(u.cd - dt, 0)
	u.hit_t = max(u.hit_t - dt, 0)
	if u.kind == .Shield {shield_update(g, u, dt); return}

	rng := def.range
	if u.kind == .Archer do rng += TERRAIN[here].range_bonus
	can_attack := u.kind != .Archer || TERRAIN[here].archer_shoot

	// 狙う敵ユニット(騎兵は aggro=0 で無視)
	ti, td := -1, f32(1e9)
	if def.aggro > 0 {
		look := max(def.aggro, rng + LEVEL_RANGE_BONUS * 2) // 高い所からは遠くまで狙える
		for &v, j in g.units {
			if v.team == u.team do continue
			dd := linalg.length(v.pos - u.pos) - (v.kind == .Shield ? SHIELD_RADIUS : 0)
			if dd > look || dd >= td do continue
			if u.kind != .Archer && !line_clear(g, u.pos, v.pos) do continue
			ti, td = j, dd
		}
	}
	if def.aggro == 0 {
		// 騎兵は敵を無視するが、道をふさぐ盾だけは叩く
		for &v, j in g.units {
			if v.team == u.team || v.kind != .Shield do continue
			dd := linalg.length(v.pos - u.pos) - SHIELD_RADIUS
			if dd < td {ti, td = j, dd}
		}
	}
	eb := &g.bases[1 - u.team]
	bd := linalg.length(eb.pos - u.pos) - BASE_RADIUS

	if can_attack && ti >= 0 && td <= rng + level_range_bonus(g, u, g.units[ti].pos) {
		if u.cd == 0 do attack_unit(g, u, &g.units[ti])
		return
	}
	if can_attack && bd <= rng + level_range_bonus(g, u, eb.pos) {
		if u.cd == 0 {
			eb.hp -= def.dmg
			eb.hit_t = 0.15
			u.cd = def.cooldown
			if u.kind == .Archer do append(&g.arrows, Arrow{u.pos, eb.pos, 0})
		}
		return
	}
	dir: V2
	if ti >= 0 && u.kind == .Infantry do dir = linalg.normalize0(g.units[ti].pos - u.pos)
	else do dir = flow_dir(g, u)
	move_unit(g, u, dir, dt)
}

attack_unit :: proc(g: ^Game, u, v: ^Unit) {
	def := UNIT_DEFS[u.kind]
	dmg := def.dmg
	here, there := terrain_at(g, u.pos), terrain_at(g, v.pos)
	// 歩兵は丘の上から、丘にいない敵を殴ると強い
	if u.kind == .Infantry && here != there do dmg *= TERRAIN[here].melee_mult
	// 歩兵は上の段から殴ると強い
	if u.kind == .Infantry && height_at(g, u.pos) - height_at(g, v.pos) >= 0.5 do dmg *= LEVEL_MELEE_MULT
	v.hp -= dmg
	v.hit_t = 0.15
	u.cd = def.cooldown
	if u.kind == .Archer do append(&g.arrows, Arrow{u.pos, v.pos, 0})
}

// 重なりを押し広げ、本陣の中に入らないようにする
separate :: proc(g: ^Game) {
	for i in 0 ..< len(g.units) {
		a := &g.units[i]
		for j in i + 1 ..< len(g.units) {
			b := &g.units[j]
			sa, sb := a.kind == .Shield, b.kind == .Shield
			if (sa || sb) && a.team == b.team do continue // 味方は盾をすり抜ける
			r := UNIT_RADIUS * 2
			if sa != sb do r = SHIELD_RADIUS + UNIT_RADIUS // 敵の盾は動かない壁
			d := b.pos - a.pos
			l := linalg.length(d)
			if l >= r || l < 1e-4 do continue
			over := d / l * (r - l)
			wa, wb := f32(0.5), f32(0.5)
			if sa && !sb do wa, wb = 0, 1
			if sb && !sa do wa, wb = 1, 0
			if can_move(g, a.pos, a.pos - over * wa) do a.pos -= over * wa
			if can_move(g, b.pos, b.pos + over * wb) do b.pos += over * wb
		}
		for &bs in g.bases {
			d := a.pos - bs.pos
			l := linalg.length(d)
			if l < BASE_RADIUS && l > 1e-4 {
				np := bs.pos + d / l * BASE_RADIUS
				if can_move(g, a.pos, np) do a.pos = np
			}
		}
	}
}

can_spawn :: proc(g: ^Game, team: int, p: V2) -> bool {
	x, _ := tile_of(p)
	in_zone := team == 0 ? (x >= 0 && x < ZONE_W) : (x >= MAP_W - ZONE_W && x < MAP_W)
	if !in_zone || !passable(g, p) do return false
	return linalg.length(p - g.bases[team].pos) > BASE_RADIUS + 0.2
}

spawn :: proc(g: ^Game, team: int, kind: Unit_Kind, p: V2) -> bool {
	def := UNIT_DEFS[kind]
	if g.over || g.elixir[team] < def.cost || !can_spawn(g, team, p) do return false
	g.elixir[team] -= def.cost
	goal := kind == .Shield ? pick_choke(g, team, p) : -1
	append(&g.units, Unit{kind = kind, team = team, pos = p, hp = def.hp, goal = goal})
	return true
}

cpu_pick :: proc() -> Unit_Kind {
	r := rand.float32()
	for k in Unit_Kind {
		r -= CPU_WEIGHTS[k]
		if r <= 0 do return k
	}
	return .Infantry
}

cpu_update :: proc(g: ^Game, team: int) {
	k := g.cpu_next[team]
	if g.elixir[team] < UNIT_DEFS[k].cost do return
	// 自陣の前寄り(戦場側の3列)にランダムに置く
	for _ in 0 ..< 30 {
		x := team == 0 ? ZONE_W - 3 + rand.int_max(3) : MAP_W - ZONE_W + rand.int_max(3)
		p := V2{f32(x) + rand.float32(), f32(rand.int_max(MAP_H)) + rand.float32()}
		if spawn(g, team, k, p) {
			g.cpu_next[team] = cpu_pick()
			return
		}
	}
}

game_update :: proc(g: ^Game, dt: f32) {
	for &a in g.arrows do a.t += dt * 3
	for i := len(g.arrows) - 1; i >= 0; i -= 1 {
		if g.arrows[i].t >= 1 do unordered_remove(&g.arrows, i)
	}
	for &b in g.bases do b.hit_t = max(b.hit_t - dt, 0)
	if g.over do return

	g.time -= dt
	for t in 0 ..< 2 do g.elixir[t] = min(g.elixir[t] + ELIXIR_PER_SEC * dt, ELIXIR_MAX)
	if g.cpu_vs_cpu do cpu_update(g, 0)
	cpu_update(g, 1)

	for i in 0 ..< len(g.units) do update_unit(g, i, dt)
	for i := len(g.units) - 1; i >= 0; i -= 1 {
		if g.units[i].hp <= 0 do ordered_remove(&g.units, i)
	}
	separate(g)

	for t in 0 ..< 2 {
		if g.bases[t].hp <= 0 {
			g.bases[t].hp = 0
			g.over, g.winner = true, 1 - t
		}
	}
	if !g.over && g.time <= 0 {
		g.time = 0
		g.over = true
		h0, h1 := g.bases[0].hp, g.bases[1].hp
		g.winner = h0 > h1 ? 0 : (h1 > h0 ? 1 : -1)
	}
}
