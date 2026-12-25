package main

import "core:fmt"
import "core:os"
import "core:strconv"
import rl "vendor:raylib"

// 使い方:  ./cafe                      普通に遊ぶ
//          ./cafe --bot                ボットが遊ぶ(窓つき)
//          ./cafe --shot a.png --at 20 [--bot] [--seed 7]
//                                      窓を出さずに、20 秒進めた絵を 1 枚書き出す

read_input :: proc() -> Input {
	in_: Input
	if rl.IsKeyDown(.A) || rl.IsKeyDown(.LEFT) {
		in_.mx -= 1
	}
	if rl.IsKeyDown(.D) || rl.IsKeyDown(.RIGHT) {
		in_.mx += 1
	}
	if rl.IsKeyDown(.W) || rl.IsKeyDown(.UP) {
		in_.my -= 1
	}
	if rl.IsKeyDown(.S) || rl.IsKeyDown(.DOWN) {
		in_.my += 1
	}
	in_.act = rl.IsKeyPressed(.SPACE) || rl.IsKeyPressed(.ENTER)
	in_.drop = rl.IsKeyPressed(.X) || rl.IsKeyPressed(.BACKSPACE)
	switch {
	case rl.IsKeyPressed(.ONE):
		in_.top = 1
	case rl.IsKeyPressed(.TWO):
		in_.top = 2
	case rl.IsKeyPressed(.THREE):
		in_.top = 3
	}
	return in_
}

render :: proc(g: ^Game, rt: rl.RenderTexture2D) {
	rl.BeginTextureMode(rt)
	rl.ClearBackground(rl.BLACK)
	draw_world(g)
	switch g.phase {
	case .Title:
		draw_title(g)
	case .Play:
		draw_hud(g)
	case .Result:
		draw_result(g)
	}
	rl.EndTextureMode()
}

main :: proc() {
	shot := ""
	shot_at: f32 = 10
	bot := false
	seed: i32 = 1
	args := os.args[1:]
	for i := 0; i < len(args); i += 1 {
		switch args[i] {
		case "--shot":
			i += 1
			shot = args[i]
		case "--at":
			i += 1
			v, _ := strconv.parse_f32(args[i])
			shot_at = v
		case "--bot":
			bot = true
		case "--seed":
			i += 1
			v, _ := strconv.parse_int(args[i])
			seed = i32(v)
		}
	}
	headless := shot != ""
	if headless {
		rl.SetConfigFlags({.WINDOW_HIDDEN})
	}
	rl.SetTraceLogLevel(.WARNING)
	rl.InitWindow(SCREEN_W * SCALE, SCREEN_H * SCALE, "CAFE DAY")
	defer rl.CloseWindow()
	rl.SetTargetFPS(60)
	if !headless {
		rl.InitAudioDevice()
	}
	defer if !headless {
		rl.CloseAudioDevice()
	}
	load_sounds()
	rl.SetRandomSeed(u32(seed))

	rt := rl.LoadRenderTexture(SCREEN_W, SCREEN_H)
	rl.SetTextureFilter(rt.texture, .POINT)

	g: Game
	game_init(&g, headless && bot)

	if headless {
		n := int(shot_at * 60)
		for _ in 0 ..< n {
			in_ := bot ? bot_input(&g) : Input{}
			update(&g, in_, DT)
		}
		render(&g, rt)
		img := rl.LoadImageFromTexture(rt.texture)
		rl.ImageFlipVertical(&img)
		rl.ImageResizeNN(&img, SCREEN_W * 3, SCREEN_H * 3)
		rl.ExportImage(img, fmt.ctprintf("%s", shot))
		fmt.printf("%s coins=%d served=%d lost=%d phase=%v t=%.1f\n", shot, g.coins, g.served, g.lost, g.phase, g.time)
		return
	}

	acc: f32 = 0
	for !rl.WindowShouldClose() {
		acc += min(rl.GetFrameTime(), 0.1)
		for acc >= DT {
			in_ := bot ? bot_input(&g) : read_input()
			update(&g, in_, DT)
			acc -= DT
		}
		render(&g, rt)
		rl.BeginDrawing()
		rl.ClearBackground(rl.BLACK)
		rl.DrawTexturePro(
			rt.texture,
			{0, 0, SCREEN_W, -SCREEN_H},
			{0, 0, SCREEN_W * SCALE, SCREEN_H * SCALE},
			{0, 0},
			0,
			rl.WHITE,
		)
		rl.EndDrawing()
		free_all(context.temp_allocator)
	}
}
