package main

// --bot: 人の代わりに遊ぶ(動作確認と、撮影・デモ用)。1 つずつ運ぶ素朴な動き。

bot_input :: proc(g: ^Game) -> Input {
	in_: Input
	if g.phase != .Play {
		in_.act = true
		return in_
	}
	p := g.player
	if p.brewing {
		in_.act = abs(p.gauge - p.zone) < 0.025
		return in_
	}
	tx, ty: f32
	have := false
	if p.hold == .None {
		best, bp := -1, f32(1e9)
		for c, i in g.custs {
			if c.state == .Waiting && c.patience < bp {
				best, bp = i, c.patience
			}
		}
		if best >= 0 {
			for s, si in STATIONS {
				if s.item == g.custs[best].order {
					tx, ty = station_pos(si)
					have = true
				}
			}
		}
	} else {
		for c in g.custs {
			if c.state == .Waiting && c.order == p.hold {
				cx, cy := table_center(c.table)
				tx, ty = cx, min(cy + 18, 138)
				have = true
			}
		}
	}
	if !have {
		return in_
	}
	dx, dy := tx - p.x, ty - p.y
	// 遠い横移動は、いったん下の通路(y=138)まで降りて渡る。テーブルに引っかからないため
	left_only := p.x < 98 && tx < 98
	if abs(dx) > 2 && !left_only {
		if p.y < 136 {
			in_.my = 1
		} else {
			in_.mx = dx > 0 ? 1 : -1
		}
	} else {
		if abs(dx) > 1.5 {
			in_.mx = dx > 0 ? 1 : -1
		}
		if abs(dy) > 1.5 {
			in_.my = dy > 0 ? 1 : -1
		}
	}
	if in_.mx == 0 && in_.my == 0 {
		in_.act = true
	}
	return in_
}
