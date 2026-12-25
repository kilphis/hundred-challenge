package main

import "core:fmt"
import "core:slice"
import rl "vendor:raylib"

Draw_Kind :: enum {
	Chair,
	Customer,
	Table,
	Player,
	Plant,
}

Draw :: struct {
	y:    f32,
	kind: Draw_Kind,
	i:    int,
}

COL_TEXT :: rl.Color{253, 233, 197, 255}
COL_GOLD :: rl.Color{255, 233, 160, 255}

draw_background :: proc() {
	for x in 0 ..< 15 {
		draw_tex("assets/tiles/wall_panel_top.png", f32(x * 16), 0)
		draw_tex("assets/tiles/wall_panel_bottom.png", f32(x * 16), 16)
		for y in 2 ..< 9 {
			f := (x + y) % 2 == 0 ? "assets/tiles/floor_wood_a.png" : "assets/tiles/floor_wood_b.png"
			draw_tex(f, f32(x * 16), f32(y * 16))
		}
	}
	draw_tex("assets/tiles/window_day.png", 112, 0)
	draw_tex("assets/tiles/window_day.png", 160, 0)
	draw_tex("assets/tiles/door_wood.png", 206, 16)
	for x in 0 ..< 6 {
		draw_tex("assets/tiles/counter_top.png", f32(x * 16), 32)
		draw_tex("assets/tiles/counter_front.png", f32(x * 16), 48)
	}
	for s in STATIONS {
		if s.kind == .Machine {
			draw_tex("assets/furn/machine.png", s.x, 28)
		} else {
			draw_tex("assets/furn/cakecase.png", s.x, 34)
		}
		draw_tex(ITEM_ICON[s.item], s.x + 2, 49)
	}
	// 盛り付け台(四角い机 2 つ。トッピング 3 種が 1・2・3 キー)
	draw_tex("assets/furn/table_square.png", PLATE_X, PLATE_Y)
	draw_tex("assets/furn/table_square.png", PLATE_X + 32, PLATE_Y)
	for t in 1 ..< len(Topping) {
		x := PLATE_X + 6 + f32(t - 1) * 18
		draw_tex(TOP_ICON[Topping(t)], x, PLATE_Y - 4)
		draw_text(fmt.tprintf("%d", t), int(x) + 5, int(PLATE_Y) + 13, COL_GOLD)
	}
}

shadow :: proc(x, y: f32, r: f32) {
	rl.DrawEllipse(i32(x), i32(y), r, 2, rl.Color{22, 27, 47, 70})
}

draw_world :: proc(g: ^Game) {
	draw_background()
	cmds: [32]Draw
	n := 0
	add :: proc(cmds: ^[32]Draw, n: ^int, d: Draw) {
		cmds[n^] = d
		n^ += 1
	}
	for _, i in TABLES {
		add(&cmds, &n, Draw{TABLES[i].y + 28, .Chair, i})
		add(&cmds, &n, Draw{TABLES[i].y + 30, .Table, i})
	}
	for c, i in g.custs {
		switch c.state {
		case .Inactive:
		case .Waiting, .Eating:
			add(&cmds, &n, Draw{TABLES[c.table].y + 29, .Customer, i})
		case .Entering, .Leaving:
			add(&cmds, &n, Draw{c.y, .Customer, i})
		}
	}
	add(&cmds, &n, Draw{g.player.y, .Player, 0})
	add(&cmds, &n, Draw{138, .Plant, 0})
	slice.sort_by(cmds[:n], proc(a, b: Draw) -> bool {
		if a.y != b.y {
			return a.y < b.y
		}
		return int(a.kind) < int(b.kind)
	})
	for d in cmds[:n] {
		switch d.kind {
		case .Chair:
			draw_tex("assets/furn/chair_front.png", TABLES[d.i].x, TABLES[d.i].y - 14)
		case .Table:
			draw_tex("assets/furn/table_round.png", TABLES[d.i].x, TABLES[d.i].y)
			for c in g.custs {
				if c.state == .Eating && c.table == d.i {
					draw_tex(ITEM_ICON[c.order], TABLES[d.i].x + 8, TABLES[d.i].y - 3)
				}
			}
		case .Customer:
			c := g.custs[d.i]
			moving := c.state == .Entering || c.state == .Leaving
			if moving {
				shadow(c.x, c.y, 6)
			}
			draw_char(CUSTOMER_SHEETS[c.variant], c.dir, walk_frame(c.anim, moving), c.x, c.y)
		case .Player:
			p := g.player
			shadow(p.x, p.y, 6)
			draw_char("assets/chars/barista.png", p.dir, walk_frame(p.anim, p.moving), p.x, p.y)
			if p.hold != .None {
				bob := f32(int(g.time * 6) % 2)
				draw_tex(ITEM_ICON[p.hold], p.x - 8, p.y - 42 - bob)
				draw_mini_tops(p.tops, p.tn, p.x + 9, p.y - 42 - bob)
			}
		case .Plant:
			draw_tex("assets/furn/plant_tall.png", 204, 112)
		}
	}
	draw_bubbles(g)
	draw_fxs()
	if g.player.brewing {
		draw_gauge(g)
	}
}

draw_bubbles :: proc(g: ^Game) {
	for c in g.custs {
		if c.state != .Waiting {
			continue
		}
		sx, sy := seat_pos(c.table)
		bx, by := sx - 10, sy - 24 - 24
		draw_tex("assets/ui/bubble.png", bx, by)
		draw_tex(ITEM_ICON[c.order], bx + 2, by + 2)
		draw_mini_tops(c.tops, c.tn, bx + 21, by + 3)
		k := c.patience / c.max_pat
		col := rl.Color{134, 179, 94, 255}
		if k < 0.5 {
			col = rl.Color{244, 192, 78, 255}
		}
		if k < 0.25 {
			col = rl.Color{207, 77, 74, 255}
		}
		rl.DrawRectangle(i32(bx), i32(by - 4), 20, 3, rl.Color{22, 27, 47, 255})
		rl.DrawRectangle(i32(bx), i32(by - 4), i32(20 * k), 3, col)
	}
}

// トッピングの小さい絵(8x8)を縦に並べた札
draw_mini_tops :: proc(tops: [2]Topping, n: int, x, y: f32) {
	if n == 0 {
		return
	}
	h := i32(2 + n * 9)
	rl.DrawRectangle(i32(x), i32(y), 12, h, rl.Color{22, 27, 47, 255})
	rl.DrawRectangle(i32(x) + 1, i32(y) + 1, 10, h - 2, rl.Color{246, 231, 200, 255})
	for i in 0 ..< n {
		draw_tex_s(TOP_ICON[tops[i]], x + 2, y + 2 + f32(i) * 9, 8, 8)
	}
}

draw_gauge :: proc(g: ^Game) {
	p := g.player
	w: f32 = 48
	x := clamp(p.x - w / 2, 2, SCREEN_W - w - 2)
	y := p.y - 44
	rl.DrawRectangle(i32(x - 1), i32(y - 1), i32(w + 2), 8, rl.Color{22, 27, 47, 255})
	rl.DrawRectangle(i32(x), i32(y), i32(w), 6, rl.Color{59, 75, 119, 255})
	gx := x + (p.zone - BREW_GOOD) * w
	rl.DrawRectangle(i32(gx), i32(y), i32(BREW_GOOD * 2 * w), 6, rl.Color{244, 192, 78, 255})
	px := x + (p.zone - BREW_PERFECT) * w
	rl.DrawRectangle(i32(px), i32(y), i32(BREW_PERFECT * 2 * w), 6, rl.Color{134, 179, 94, 255})
	rl.DrawRectangle(i32(x + p.gauge * w) - 1, i32(y - 2), 2, 10, rl.Color{241, 241, 244, 255})
	draw_tex(ITEM_ICON[STATIONS[p.st].item], p.x - 8, y - 18)
}

draw_hud :: proc(g: ^Game) {
	draw_text(fmt.tprintf("COINS %d", g.coins), 4, 3, COL_GOLD)
	left := int(DAY_SECONDS - g.time + 0.99)
	draw_text(fmt.tprintf("TIME %d", left), SCREEN_W - 4 - text_width(fmt.tprintf("TIME %d", left)), 3, COL_TEXT)
	if g.combo >= 2 {
		draw_text(fmt.tprintf("COMBO x%d", g.combo), 4, 15, rl.Color{240, 138, 106, 255})
	}
	// 操作のヒント
	p := g.player
	hint := ""
	if !p.brewing {
		if si := near_station(p); si >= 0 && p.hold == .None {
			hint = STATIONS[si].kind == .Machine ? "SPACE: BREW" : "SPACE: TAKE"
		} else if p.hold != .None && near_plating(p) {
			hint = "1 2 3: TOPPING"
		} else if ti := near_table(p); ti >= 0 && p.hold != .None {
			hint = "SPACE: SERVE"
		}
	} else {
		hint = "SPACE: STOP IN THE GREEN"
	}
	if hint != "" {
		draw_text(hint, SCREEN_W / 2, 132, COL_TEXT, true)
	}
	if p.hold != .None {
		draw_text("X: DROP", SCREEN_W - 4 - text_width("X: DROP"), 132, COL_TEXT)
	} else if p.brewing {
		draw_text("X: CANCEL", SCREEN_W - 4 - text_width("X: CANCEL"), 132, COL_TEXT)
	}
}

big_text :: proc(s: string, x, y, size: int, col: rl.Color) {
	c := fmt.ctprintf("%s", s)
	px := x - int(rl.MeasureText(c, i32(size))) / 2
	rl.DrawText(c, i32(px + 2), i32(y + 2), i32(size), rl.Color{22, 27, 47, 255})
	rl.DrawText(c, i32(px), i32(y), i32(size), col)
}

draw_title :: proc(g: ^Game) {
	rl.DrawRectangle(0, 0, SCREEN_W, SCREEN_H, rl.Color{22, 27, 47, 170})
	big_text("CAFE DAY", SCREEN_W / 2, 30, 24, COL_GOLD)
	draw_text("WASD / ARROWS: MOVE", SCREEN_W / 2, 70, COL_TEXT, true)
	draw_text("SPACE: BREW / TAKE / SERVE", SCREEN_W / 2, 82, COL_TEXT, true)
	draw_text("1 2 3: TOPPINGS AT THE LEFT TABLE", SCREEN_W / 2, 94, COL_TEXT, true)
	draw_text("X: DROP    MATCH THE BUBBLE", SCREEN_W / 2, 106, COL_TEXT, true)
	if int(g.t_phase * 2) % 2 == 0 {
		draw_text("PRESS SPACE", SCREEN_W / 2, 122, COL_GOLD, true)
	}
}

draw_result :: proc(g: ^Game) {
	rl.DrawRectangle(0, 0, SCREEN_W, SCREEN_H, rl.Color{22, 27, 47, 190})
	big_text("TIME UP!", SCREEN_W / 2, 18, 20, COL_GOLD)
	draw_text(fmt.tprintf("COINS %d", g.coins), SCREEN_W / 2, 52, COL_GOLD, true)
	draw_text(fmt.tprintf("SERVED %d   LOST %d", g.served, g.lost), SCREEN_W / 2, 66, COL_TEXT, true)
	draw_text(fmt.tprintf("BEST COMBO %d", g.best_combo), SCREEN_W / 2, 78, COL_TEXT, true)
	stars := g.coins >= 350 ? 3 : g.coins >= 200 ? 2 : g.coins >= 80 ? 1 : 0
	for i in 0 ..< 3 {
		tint := i < stars ? rl.WHITE : rl.Color{255, 255, 255, 50}
		draw_tex("assets/food/sparkle.png", f32(104 + i * 16), 94, false, tint)
	}
	if g.t_phase > 0.8 && int(g.t_phase * 2) % 2 == 0 {
		draw_text("PRESS SPACE", SCREEN_W / 2, 120, COL_TEXT, true)
	}
}
