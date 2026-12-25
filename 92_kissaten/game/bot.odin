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
		// 持っている品: 完全に合う客がいれば席へ。品だけ合うならトッピングを足しに盛り付け台へ
		exact, part := -1, -1
		for c, i in g.custs {
			if c.state != .Waiting || c.order != p.hold {
				continue
			}
			if c.tops == p.tops {
				exact = i
			} else if p.tn < c.tn && topping_subset(p, c) {
				part = i
			}
		}
		if exact >= 0 {
			cx, cy := table_center(g.custs[exact].table)
			tx, ty = cx, min(cy + 18, 138)
			have = true
		} else if part >= 0 {
			if near_plating(p) {
				for i in 0 ..< g.custs[part].tn {
					t := g.custs[part].tops[i]
					if t != p.tops[0] && t != p.tops[1] {
						in_.top = int(t)
						return in_
					}
				}
			}
			tx, ty = PLATE_X + 32, 130
			have = true
		} else {
			in_.drop = true // 合う客がもういない
			return in_
		}
	}
	if !have {
		return in_
	}
	dx, dy := tx - p.x, ty - p.y
	// 遠い横移動は、いったん下の通路(y=138)まで降りて渡る。テーブルに引っかからないため
	left_only := p.x < 98 && tx < 98
	if ty < 80 && tx < 98 && p.y > 96 {
		// 下の方から機械・棚へ行くとき: 盛り付け台の右の通路(x=90)を上る
		if abs(p.x - 90) > 2 {
			if p.y < 136 {
				in_.my = 1
			} else {
				in_.mx = p.x > 90 ? -1 : 1
			}
		} else {
			in_.my = -1
		}
		return in_
	}
	if ty > PLATE_Y + 30 && tx < 84 && p.y < PLATE_Y + 32 {
		// 盛り付け台の上側から台の手前へ行くとき: 台の左端(x<14)まで寄ってから真下へ降りる
		if p.x >= PLATE_X - 2 && p.x < 84 {
			in_.mx = -1
		} else {
			in_.my = 1
		}
		return in_
	}
	if abs(dx) > 2 && !left_only {
		if p.y < 136 && p.x > PLATE_X && p.x < 82 && p.y < PLATE_Y + 32 {
			in_.mx = 1 // 盛り付け台の真上にいる: 右へ抜けてから降りる
		} else if p.y < 136 {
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

// 持っているトッピングが、客の注文の中に全部入っているか
topping_subset :: proc(p: Player, c: Customer) -> bool {
	for i in 0 ..< p.tn {
		found := false
		for j in 0 ..< c.tn {
			if c.tops[j] == p.tops[i] {
				found = true
			}
		}
		if !found {
			return false
		}
	}
	return true
}
