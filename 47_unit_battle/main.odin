package main

// 画面・操作・HUD。起動: odin run . / CPU対CPU: odin run . -- --cpu
// 撮影(ウィンドウを出さない): odin run . -- --shot shots/a.png --at 40

import "core:fmt"
import "core:os"
import "core:strconv"
import rl "vendor:raylib"

ALL_TEXT :: "は盾線進む道段差川と橋なしマップ青赤み歩兵弓兵騎兵自陣敵陣本陣残り勝利敗北引き分けでもう一度選択クリック召喚モード霧速度対やり直しのCPU戦場あなたの0123456789/:.-+xX abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ()[]|・「」、。"

font: rl.Font

text :: proc(s: cstring, x, y: f32, size: f32, col: rl.Color) {
	rl.DrawTextEx(font, s, {x, y}, size, 1, col)
}

text_c :: proc(s: cstring, cx, y: f32, size: f32, col: rl.Color) {
	w := rl.MeasureTextEx(font, s, size, 1).x
	rl.DrawTextEx(font, s, {cx - w / 2, y}, size, 1, col)
}

CARD_W :: f32(150)
CARD_H :: f32(70)
CARD_Y :: f32(668)

card_rect :: proc(k: Unit_Kind) -> rl.Rectangle {
	n := f32(len(Unit_Kind))
	x0 := f32(SCREEN_W) / 2 - (n * CARD_W + (n - 1) * 12) / 2
	return {x0 + f32(int(k)) * (CARD_W + 12), CARD_Y, CARD_W, CARD_H}
}

draw_hud :: proc(g: ^Game, selected: Unit_Kind) {
	// 上: 両陣の本陣の体力と残り時間
	for t in 0 ..< 2 {
		x := t == 0 ? f32(24) : f32(SCREEN_W) - 324
		rl.DrawRectangleRec({x, 16, 300, 14}, {0, 0, 0, 140})
		rl.DrawRectangleRec({x, 16, 300 * g.bases[t].hp / BASE_HP, 14}, TEAM_COLOR[t])
		label := t == 0 ? "自陣の本陣" : "敵陣の本陣"
		text(fmt.ctprintf("%s  %d", label, int(g.bases[t].hp)), x, 34, 18, rl.RAYWHITE)
	}
	m := int(g.time) / 60
	s := int(g.time) % 60
	text_c(fmt.ctprintf("%d:%02d", m, s), f32(SCREEN_W) / 2, 10, 30, rl.RAYWHITE)
	mode := g.cpu_vs_cpu ? cstring("CPU 対 CPU") : cstring("あなた 対 CPU")
	text_c(fmt.ctprintf("%s   マップ %s   霧 %s", mode, MAPS[g.map_idx].name, g.fog ? "ON" : "OFF"), f32(SCREEN_W) / 2, 44, 16, {200, 200, 210, 255})

	// 下: 資源とカード
	rl.DrawRectangle(0, SCREEN_H - 112, SCREEN_W, 112, {0, 0, 0, 120})
	e := g.elixir[0]
	bx := f32(SCREEN_W) / 2 - 250
	for i in 0 ..< int(ELIXIR_MAX) {
		r := rl.Rectangle{bx + f32(i) * 50, 646, 46, 12}
		rl.DrawRectangleRec(r, {40, 40, 50, 255})
		fill := clamp(e - f32(i), 0, 1)
		rl.DrawRectangleRec({r.x, r.y, r.width * fill, r.height}, {200, 90, 220, 255})
	}
	text(fmt.ctprintf("%.1f", e), bx + 506, 640, 20, rl.RAYWHITE)
	for k in Unit_Kind {
		d := UNIT_DEFS[k]
		r := card_rect(k)
		ok := e >= d.cost
		bg := ok ? rl.Color{60, 70, 90, 255} : rl.Color{45, 45, 50, 255}
		rl.DrawRectangleRec(r, bg)
		if k == selected do rl.DrawRectangleLinesEx(r, 3, {255, 220, 90, 255})
		fg := ok ? rl.RAYWHITE : rl.GRAY
		text(fmt.ctprintf("%d", int(k) + 1), r.x + 8, r.y + 6, 16, {180, 180, 190, 255})
		text_c(d.name, r.x + r.width / 2, r.y + 12, 24, fg)
		text_c(fmt.ctprintf("%d", int(d.cost)), r.x + r.width / 2, r.y + 42, 20, {220, 150, 240, 255})
	}
	text("1-4 選択  クリック 召喚(自陣のみ。線は進む道)  Tab モード  M マップ  F 霧  S 速度  R やり直し", 24, f32(SCREEN_H) - 26, 16, {170, 170, 180, 255})

	if g.over {
		rl.DrawRectangle(0, 0, SCREEN_W, SCREEN_H, {0, 0, 0, 120})
		msg: cstring = "引き分け"
		if g.winner == 0 do msg = g.cpu_vs_cpu ? "青の勝利" : "勝利"
		if g.winner == 1 do msg = g.cpu_vs_cpu ? "赤の勝利" : "敗北"
		text_c(msg, f32(SCREEN_W) / 2, 300, 64, rl.RAYWHITE)
		text_c("R でもう一度", f32(SCREEN_W) / 2, 380, 24, rl.RAYWHITE)
	}
}

// マウスが指すマス。高い段は上にずれて見えるので、手前のマスから高さ込みで当てる
pick :: proc(g: ^Game, m: rl.Vector2) -> (V2, bool) {
	for k := MAP_H - 1; k >= -(MAP_W - 1); k -= 1 {
		for x in 0 ..< MAP_W {
			y := x + k
			if y < 0 || y >= MAP_H do continue
			c := corner_heights(g, x, y)
			q := screen_to_tile({m.x, m.y + (c[0] + c[1] + c[2] + c[3]) / 4})
			qx, qy := tile_of(q)
			if qx == x && qy == y do return q, true
		}
	}
	return {}, false
}

draw_hover :: proc(g: ^Game, selected: Unit_Kind) {
	if g.cpu_vs_cpu || g.over do return
	p, hit := pick(g, rl.GetMousePosition())
	if !hit do return
	x, y := tile_of(p)
	ok := can_spawn(g, 0, p) && g.elixir[0] >= UNIT_DEFS[selected].cost
	col := ok ? rl.Color{120, 255, 140, 200} : rl.Color{255, 90, 90, 160}
	c := corner_heights(g, x, y)
	fx, fy := f32(x), f32(y)
	pts := [5]rl.Vector2{iso({fx, fy}, c[0]), iso({fx + 1, fy}, c[1]), iso({fx + 1, fy + 1}, c[2]), iso({fx, fy + 1}, c[3]), iso({fx, fy}, c[0])}
	rl.DrawLineStrip(&pts[0], 5, col)
	if can_spawn(g, 0, p) do draw_path(g, 0, selected, p)
}

draw_scene :: proc(g: ^Game, now: f32, selected: Unit_Kind) {
	rl.ClearBackground(BG_COLOR)
	draw_world(g, now)
	draw_hover(g, selected)
	draw_hud(g, selected)
}

load_font :: proc() {
	n: i32
	cps := rl.LoadCodepoints(ALL_TEXT, &n)
	font = rl.LoadFontEx(FONT_PATH, 64, cps, n)
	rl.UnloadCodepoints(cps)
	if font.texture.id == 0 do font = rl.GetFontDefault()
	else do rl.SetTextureFilter(font.texture, .BILINEAR)
}

main :: proc() {
	cpu := false
	paths := false
	map_idx := 0
	shot: string
	at := f32(40)
	args := os.args
	for i := 1; i < len(args); i += 1 {
		switch args[i] {
		case "--cpu": cpu = true
		case "--paths": paths = true
		case "--map": if i + 1 < len(args) {v, _ := strconv.parse_int(args[i + 1]); map_idx = v % len(MAPS); i += 1}
		case "--shot": if i + 1 < len(args) {shot = args[i + 1]; i += 1}
		case "--at": if i + 1 < len(args) {v, _ := strconv.parse_f64(args[i + 1]); at = f32(v); i += 1}
		}
	}

	if shot != "" do rl.SetConfigFlags({.WINDOW_HIDDEN})
	rl.InitWindow(SCREEN_W, SCREEN_H, "day47 陣取り進軍")
	defer rl.CloseWindow()
	rl.SetTargetFPS(60)
	load_font()

	g: Game
	g.map_idx = map_idx
	game_reset(&g, cpu || shot != "")
	selected := Unit_Kind.Infantry

	if shot != "" {
		// 決まった秒数だけ進めて、画面外のテクスチャに描いて保存する
		for t := f32(0); t < at; t += 1.0 / 60 do game_update(&g, 1.0 / 60)
		rt := rl.LoadRenderTexture(SCREEN_W, SCREEN_H)
		rl.BeginTextureMode(rt)
		draw_scene(&g, at, selected)
		if paths {
			// 確かめ用: 自陣の2か所から、4兵種の道を出す
			for sp in ([2]V2{{4.5, 2.5}, {4.5, 9.5}}) do for k in Unit_Kind do draw_path(&g, 0, k, sp)
		}
		rl.EndTextureMode()
		img := rl.LoadImageFromTexture(rt.texture)
		rl.ImageFlipVertical(&img)
		rl.ExportImage(img, fmt.ctprintf("%s", shot))
		fmt.printfln("残り %.0f秒  本陣 青 %.0f / 赤 %.0f  ユニット %d  勝者 %d", g.time, g.bases[0].hp, g.bases[1].hp, len(g.units), g.winner)
		return
	}

	speed := 1
	now := f32(0)
	for !rl.WindowShouldClose() {
		if rl.IsKeyPressed(.ONE) do selected = .Infantry
		if rl.IsKeyPressed(.TWO) do selected = .Archer
		if rl.IsKeyPressed(.THREE) do selected = .Cavalry
		if rl.IsKeyPressed(.FOUR) do selected = .Shield
		if rl.IsKeyPressed(.R) do game_reset(&g, g.cpu_vs_cpu)
		if rl.IsKeyPressed(.TAB) do game_reset(&g, !g.cpu_vs_cpu)
		if rl.IsKeyPressed(.M) {g.map_idx = (g.map_idx + 1) % len(MAPS); game_reset(&g, g.cpu_vs_cpu)}
		if rl.IsKeyPressed(.F) do g.fog = !g.fog
		if rl.IsKeyPressed(.S) do speed = speed >= 4 ? 1 : speed * 2
		if rl.IsMouseButtonPressed(.LEFT) {
			m := rl.GetMousePosition()
			hit := false
			for k in Unit_Kind {
				if rl.CheckCollisionPointRec(m, card_rect(k)) {selected = k; hit = true}
			}
			if !hit && !g.cpu_vs_cpu {
				if p, ok := pick(&g, m); ok do spawn(&g, 0, selected, p)
			}
		}
		for _ in 0 ..< speed do game_update(&g, 1.0 / 60)
		now += rl.GetFrameTime()

		rl.BeginDrawing()
		draw_scene(&g, now, selected)
		if speed > 1 do text(fmt.ctprintf("x%d", speed), f32(SCREEN_W) - 60, 52, 20, {255, 220, 90, 255})
		rl.EndDrawing()
		free_all(context.temp_allocator)
	}
}
