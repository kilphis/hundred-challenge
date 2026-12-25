package main

import "core:fmt"
import "core:math"
import rl "vendor:raylib"

Phase :: enum {
	Title,
	Play,
	Result,
}

Cust_State :: enum {
	Inactive,
	Entering,
	Waiting,
	Eating,
	Leaving,
}

Customer :: struct {
	state:   Cust_State,
	variant: int,
	x, y:    f32, // 足元
	dir:     int,
	anim:    f32,
	table:   int,
	order:   Item,
	tops:    [2]Topping,
	tn:      int,
	patience: f32,
	max_pat: f32,
	t:       f32,
}

Player :: struct {
	x, y:    f32,
	dir:     int,
	anim:    f32,
	moving:  bool,
	hold:    Item,
	hold_q:  int, // 0 失敗 / 1 良い / 2 完璧
	tops:    [2]Topping, // 載せたトッピング(小さい順)
	tn:      int,
	brewing: bool,
	st:      int, // 淹れている station
	gauge:   f32, // 0..1
	gdir:    f32,
	zone:    f32, // 当たりの中心
	step_t:  f32,
}

Input :: struct {
	mx, my: int,
	act:    bool, // 押した瞬間
	drop:   bool, // 捨てる / 淹れるのをやめる(押した瞬間)
	top:    int, // 1〜3: トッピングを載せる(押した瞬間)
}

Game :: struct {
	phase:      Phase,
	time:       f32, // 経過
	coins:      int,
	served:     int,
	lost:       int,
	combo:      int,
	best_combo: int,
	spawn_t:    f32,
	player:     Player,
	custs:      [6]Customer,
	table_used: [len(TABLES)]bool,
	t_phase:    f32,
}

game_init :: proc(g: ^Game, start_playing: bool) {
	g^ = {}
	g.player = Player {
		x   = 88,
		y   = 96,
		dir = 0,
	}
	g.spawn_t = SPAWN_FIRST
	g.phase = start_playing ? .Play : .Title
	clear(&fxs)
	clear(&pops)
}

// ---- 障害物 ----
blocked :: proc(x, y: f32) -> bool {
	if x < PLAY_MIN_X || x > PLAY_MAX_X || y < PLAY_MIN_Y || y > PLAY_MAX_Y {
		return true
	}
	if x < 98 && y < 66 { 	// カウンター
		return true
	}
	if x > PLATE_X + 3 && x < PLATE_X + 61 && y > PLATE_Y + 12 && y < PLATE_Y + 30 {
		return true
	}
	for t in TABLES {
		if x > t.x + 3 && x < t.x + 29 && y > t.y + 12 && y < t.y + 30 {
			return true
		}
	}
	return false
}

station_pos :: proc(i: int) -> (f32, f32) {
	return STATIONS[i].x + 10, STATION_STAND_Y
}

table_center :: proc(i: int) -> (f32, f32) {
	return TABLES[i].x + 16, TABLES[i].y + 26
}

seat_pos :: proc(i: int) -> (f32, f32) {
	return TABLES[i].x + 16, TABLES[i].y + 10
}

near_station :: proc(p: Player) -> int {
	for s, i in STATIONS {
		cx, cy := station_pos(i)
		_ = s
		if abs(p.x - cx) < 13 && abs(p.y - cy) < 9 {
			return i
		}
	}
	return -1
}

// 盛り付け台の手前(下)に立っているか
near_plating :: proc(p: Player) -> bool {
	return p.x > PLATE_X - 2 && p.x < PLATE_X + 66 && p.y > PLATE_Y + 30 && p.y <= PLAY_MAX_Y
}

set_hold :: proc(p: ^Player, item: Item, q: int) {
	p.hold, p.hold_q = item, q
	p.tops, p.tn = {}, 0
}

near_table :: proc(p: Player) -> int {
	best, bd := -1, f32(30)
	for _, i in TABLES {
		cx, cy := table_center(i)
		d := math.sqrt((p.x - cx) * (p.x - cx) + (p.y - cy) * (p.y - cy))
		if d < bd {
			best, bd = i, d
		}
	}
	return best
}

// ---- 1 コマの更新 ----
update :: proc(g: ^Game, in_: Input, dt: f32) {
	g.t_phase += dt
	update_fx(dt)
	switch g.phase {
	case .Title:
		if in_.act {
			play(.Start)
			g.phase = .Play
			g.t_phase = 0
		}
	case .Play:
		update_play(g, in_, dt)
	case .Result:
		if in_.act && g.t_phase > 0.8 {
			game_init(g, false)
		}
	}
}

update_play :: proc(g: ^Game, in_: Input, dt: f32) {
	g.time += dt
	if g.time >= DAY_SECONDS {
		g.phase = .Result
		g.t_phase = 0
		play(g.coins >= 200 ? .Win : .Time_Up)
		if g.coins >= 200 {
			spawn_fx(.Star_Burst, 80, 60)
			spawn_fx(.Star_Burst, 160, 52)
			spawn_fx(.Star_Burst, 120, 100)
		}
		return
	}
	update_player(g, in_, dt)
	update_customers(g, dt)
}

update_player :: proc(g: ^Game, in_: Input, dt: f32) {
	p := &g.player
	if p.brewing {
		p.gauge += p.gdir * STATIONS[p.st].speed * dt
		if p.gauge >= 1 {
			p.gauge, p.gdir = 1, -1
		} else if p.gauge <= 0 {
			p.gauge, p.gdir = 0, 1
		}
		p.moving = false
		if in_.drop {
			cancel_brew(p)
		} else if in_.act {
			finish_brew(g)
		}
		return
	}
	if in_.drop && p.hold != .None {
		set_hold(p, .None, 0)
		play(.Error)
		spawn_fx(.Poof, p.x, p.y - 8)
		return
	}
	if in_.top > 0 && p.hold != .None && near_plating(p^) {
		add_topping(p, Topping(in_.top))
	}
	// 移動(軸ごとに当たりを見る)
	vx, vy := f32(in_.mx), f32(in_.my)
	p.moving = vx != 0 || vy != 0
	if p.moving {
		l := math.sqrt(vx * vx + vy * vy)
		vx, vy = vx / l * WALK_SPEED * dt, vy / l * WALK_SPEED * dt
		if !blocked(p.x + vx, p.y) {
			p.x += vx
		}
		if !blocked(p.x, p.y + vy) {
			p.y += vy
		}
		if abs(vx) > abs(vy) {
			p.dir = vx > 0 ? 2 : 3
		} else {
			p.dir = vy > 0 ? 0 : 1
		}
		p.anim += dt
		p.step_t += dt
		if p.step_t > 0.25 {
			p.step_t = 0
			play(.Step)
		}
	} else {
		p.anim = 0
	}
	if !in_.act {
		return
	}
	// Space: 機械・棚 → 席
	if si := near_station(p^); si >= 0 && p.hold == .None {
		st := STATIONS[si]
		if st.kind == .Case {
			set_hold(p, st.item, 2)
			play(.Ok)
			spawn_fx(.Sparkle, p.x, p.y - 30)
		} else {
			p.brewing, p.st = true, si
			p.gauge, p.gdir = 0, 1
			p.zone = 0.35 + f32(rl.GetRandomValue(0, 30)) / 100
			play(.Click)
			spawn_fx(.Steam, STATIONS[si].x + 10, 22, 30)
		}
		return
	}
	if ti := near_table(p^); ti >= 0 {
		serve(g, ti)
	}
}

add_topping :: proc(p: ^Player, t: Topping) {
	if t == .None || p.tn >= 2 || p.tops[0] == t {
		play(.Error)
		return
	}
	p.tops[p.tn] = t
	p.tn += 1
	if p.tn == 2 && p.tops[0] > p.tops[1] {
		p.tops[0], p.tops[1] = p.tops[1], p.tops[0]
	}
	play(.Click)
	play(.Ok)
	spawn_fx(.Sparkle, p.x + 10, p.y - 36)
}

cancel_brew :: proc(p: ^Player) {
	p.brewing = false
	play(.Click)
	for &f in fxs {
		if f.loop && f.id == .Steam {
			f.life = f.t
		}
	}
}

finish_brew :: proc(g: ^Game) {
	p := &g.player
	d := abs(p.gauge - p.zone)
	st := STATIONS[p.st]
	p.brewing = false
	// 湯気はもう止める(最後に出した 1 つ)
	for &f in fxs {
		if f.loop && f.id == .Steam {
			f.life = f.t
		}
	}
	switch {
	case d <= BREW_PERFECT:
		set_hold(p, st.item, 2)
		play(.Correct)
		spawn_fx(.Glint, p.x, p.y - 34)
		spawn_text_pop("PERFECT!", p.x, p.y - 40, rl.Color{255, 233, 160, 255})
	case d <= BREW_GOOD:
		set_hold(p, st.item, 1)
		play(.Ok)
		spawn_text_pop("GOOD", p.x, p.y - 40, rl.Color{201, 221, 143, 255})
	case:
		set_hold(p, .None, 0)
		play(.Wrong)
		spawn_fx(.Splash, p.x, p.y - 8)
		spawn_text_pop("MISS", p.x, p.y - 40, rl.Color{240, 138, 106, 255})
	}
}

fmt_plus :: proc(n: int) -> string {
	return fmt.tprintf("+%d", n)
}

serve :: proc(g: ^Game, ti: int) {
	p := &g.player
	for &c in g.custs {
		if c.state != .Waiting || c.table != ti {
			continue
		}
		cx, cy := seat_pos(ti)
		if p.hold == .None {
			return
		}
		if p.hold != c.order || p.tops != c.tops {
			play(.Error)
			g.combo = 0
			spawn_icon_pop("assets/food/question.png", cx, cy - 34)
			return
		}
		gain := COINS_BASE + COINS_TOP * c.tn
		if p.hold_q == 2 {
			gain += COINS_PERFECT
			spawn_fx(.Star_Burst, cx, cy - 14)
		} else {
			spawn_fx(.Heal, cx, cy - 12)
		}
		if c.patience > c.max_pat * 0.5 {
			gain += COINS_FAST
		}
		g.combo += 1
		g.best_combo = max(g.best_combo, g.combo)
		gain += COINS_COMBO * min(g.combo - 1, 5)
		g.coins += gain
		g.served += 1
		play(.Coin)
		play(g.combo >= 3 ? .Combo3 : .Combo1)
		spawn_icon_pop("assets/food/heart.png", cx, cy - 34)
		spawn_text_pop(fmt_plus(gain), cx, cy - 46, rl.Color{255, 233, 160, 255})
		set_hold(p, .None, 0)
		c.state, c.t = .Eating, 0
		return
	}
}

// ---- 客 ----
update_customers :: proc(g: ^Game, dt: f32) {
	// 来店
	g.spawn_t -= dt
	if g.spawn_t <= 0 {
		k := g.time / DAY_SECONDS
		g.spawn_t = SPAWN_START + (SPAWN_END - SPAWN_START) * k
		spawn_customer(g)
	}
	for &c, ci in g.custs {
		_ = ci
		switch c.state {
		case .Inactive:
		case .Entering:
			sx, sy := seat_pos(c.table)
			if move_to(&c, sx, sy, dt) {
				c.state, c.dir, c.t = .Waiting, 0, 0
				spawn_fx(.Poof, sx, sy - 6)
			}
		case .Waiting:
			c.patience -= dt
			if c.patience <= 0 {
				g.lost += 1
				g.combo = 0
				sx, sy := seat_pos(c.table)
				spawn_icon_pop("assets/food/anger.png", sx, sy - 34)
				play(.Wrong)
				leave(g, &c)
			}
		case .Eating:
			c.t += dt
			if c.t >= EAT_TIME {
				leave(g, &c)
			}
		case .Leaving:
			if move_to(&c, DOOR_X, DOOR_Y, dt) {
				c.state = .Inactive
			}
		}
	}
}

leave :: proc(g: ^Game, c: ^Customer) {
	g.table_used[c.table] = false
	c.state = .Leaving
}

move_to :: proc(c: ^Customer, tx, ty, dt: f32) -> bool {
	dx, dy := tx - c.x, ty - c.y
	d := math.sqrt(dx * dx + dy * dy)
	step := CUST_SPEED * dt
	c.anim += dt
	if d <= step {
		c.x, c.y = tx, ty
		return true
	}
	c.x += dx / d * step
	c.y += dy / d * step
	if abs(dx) > abs(dy) {
		c.dir = dx > 0 ? 2 : 3
	} else {
		c.dir = dy > 0 ? 0 : 1
	}
	return false
}

spawn_customer :: proc(g: ^Game) {
	free_tables: [len(TABLES)]int
	n := 0
	for used, i in g.table_used {
		if !used {
			free_tables[n] = i
			n += 1
		}
	}
	if n == 0 {
		return
	}
	for &c in g.custs {
		if c.state != .Inactive {
			continue
		}
		ti := free_tables[rl.GetRandomValue(0, i32(n - 1))]
		g.table_used[ti] = true
		c = Customer {
			state    = .Entering,
			variant  = int(rl.GetRandomValue(0, len(CUSTOMER_SHEETS) - 1)),
			x        = DOOR_X,
			y        = DOOR_Y,
			table    = ti,
			order    = Item(rl.GetRandomValue(1, 4)),
			patience = PATIENCE,
			max_pat  = PATIENCE,
		}
		k := g.time / DAY_SECONDS
		if f32(rl.GetRandomValue(0, 99)) / 100 < TOP_CHANCE_START + (TOP_CHANCE_END - TOP_CHANCE_START) * k {
			a := Topping(rl.GetRandomValue(1, 3))
			c.tops[0], c.tn = a, 1
			if f32(rl.GetRandomValue(0, 99)) / 100 < TOP_TWO {
				b := Topping(rl.GetRandomValue(1, 3))
				if b != a {
					c.tops[1], c.tn = b, 2
					if c.tops[0] > c.tops[1] {
						c.tops[0], c.tops[1] = c.tops[1], c.tops[0]
					}
				}
			}
			c.patience += PATIENCE_TOP * f32(c.tn)
			c.max_pat = c.patience
		}
		return
	}
}
