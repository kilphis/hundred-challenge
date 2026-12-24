package main

import "core:fmt"
import "core:math"
import "core:strings"
import rl "vendor:raylib"

// ---- テクスチャ(パスで遅延読み込み) ----
textures: map[string]rl.Texture2D

tex :: proc(path: string) -> rl.Texture2D {
	if t, ok := textures[path]; ok {
		return t
	}
	c := strings.clone_to_cstring(path, context.temp_allocator)
	t := rl.LoadTexture(c)
	rl.SetTextureFilter(t, .POINT)
	textures[path] = t
	return t
}

draw_tex :: proc(path: string, x, y: f32, flip := false, tint := rl.WHITE) {
	t := tex(path)
	w, h := f32(t.width), f32(t.height)
	src := rl.Rectangle{0, 0, flip ? -w : w, h}
	rl.DrawTexturePro(t, src, {math.round(x), math.round(y), w, h}, {0, 0}, 0, tint)
}

// 縮小して描く(トッピングの小さい絵)
draw_tex_s :: proc(path: string, x, y, w, h: f32) {
	t := tex(path)
	rl.DrawTexturePro(t, {0, 0, f32(t.width), f32(t.height)}, {math.round(x), math.round(y), w, h}, {0, 0}, 0, rl.WHITE)
}

draw_region :: proc(path: string, sx, sy, sw, sh, x, y: f32, flip := false, tint := rl.WHITE) {
	t := tex(path)
	src := rl.Rectangle{sx, sy, flip ? -sw : sw, sh}
	rl.DrawTexturePro(t, src, {math.round(x), math.round(y), sw, sh}, {0, 0}, 0, tint)
}

// ---- 人物(22x24 の 4 コマ x 3 向き。向き 0 下 / 1 上 / 2 右 / 3 左=右の反転) ----
CW :: 22
CH :: 24

draw_char :: proc(sheet: string, dir: int, frame: int, fx, fy: f32, tint := rl.WHITE) {
	row := dir
	flip := false
	if dir == 3 {
		row = 2
		flip = true
	}
	draw_region(sheet, f32(frame * CW), f32(row * CH), CW, CH, fx - CW / 2, fy - CH, flip, tint)
}

// 歩きの絵のコマ(待機・足上げ・待機・足上げ)
walk_frame :: proc(anim: f32, moving: bool) -> int {
	if !moving {
		return 0
	}
	return int(anim * 8) % 4
}

// ---- エフェクト・ふわっと出る物 ----
Fx :: struct {
	id:   Fx_Id,
	x, y: f32, // 中心
	t:    f32,
	life: f32,
	loop: bool,
}
fxs: [dynamic]Fx

spawn_fx :: proc(id: Fx_Id, x, y: f32, loop_life: f32 = 0) {
	info := FX_INFO[id]
	if loop_life > 0 {
		append(&fxs, Fx{id = id, x = x, y = y, life = loop_life, loop = true})
	} else {
		append(&fxs, Fx{id = id, x = x, y = y, life = f32(info.frames) / info.fps})
	}
}

// 浮かんで消える絵(エモート)や文字
Pop :: struct {
	icon:  string, // 空なら文字
	text:  [16]u8,
	n:     int,
	col:   rl.Color,
	x, y:  f32,
	t:     f32,
	life:  f32,
}
pops: [dynamic]Pop

spawn_icon_pop :: proc(icon: string, x, y: f32) {
	append(&pops, Pop{icon = icon, x = x, y = y, life = 1.0})
}
spawn_text_pop :: proc(text: string, x, y: f32, col: rl.Color) {
	p := Pop{col = col, x = x, y = y, life = 1.1}
	p.n = min(len(text), len(p.text))
	copy(p.text[:p.n], text)
	append(&pops, p)
}

update_fx :: proc(dt: f32) {
	for i := len(fxs) - 1; i >= 0; i -= 1 {
		fxs[i].t += dt
		if fxs[i].t >= fxs[i].life {
			unordered_remove(&fxs, i)
		}
	}
	for i := len(pops) - 1; i >= 0; i -= 1 {
		pops[i].t += dt
		if pops[i].t >= pops[i].life {
			unordered_remove(&pops, i)
		}
	}
}

draw_fxs :: proc() {
	for f in fxs {
		info := FX_INFO[f.id]
		n := int(f.t * info.fps)
		if f.loop {
			n %= info.frames
		} else if n >= info.frames {
			n = info.frames - 1
		}
		draw_region(info.file, f32(n) * info.w, 0, info.w, info.h, f.x - info.w / 2, f.y - info.h / 2)
	}
	for &p in pops {
		k := p.t / p.life
		y := p.y - 14 * k
		if p.icon != "" {
			a := u8(255 * (1 - max(0, k - 0.6) / 0.4))
			draw_tex(p.icon, p.x - 8, y - 8, false, rl.Color{255, 255, 255, a})
		} else {
			draw_text(string(p.text[:p.n]), int(p.x), int(y), p.col, true)
		}
	}
}

// ---- 文字(raylib 標準フォント・英数字のみ) ----
text_width :: proc(s: string) -> int {
	return int(rl.MeasureText(fmt.ctprintf("%s", s), 10))
}

draw_text :: proc(s: string, x, y: int, col: rl.Color, center := false) {
	c := fmt.ctprintf("%s", s)
	px := x
	if center {
		px = x - int(rl.MeasureText(c, 10)) / 2
	}
	rl.DrawText(c, i32(px + 1), i32(y + 1), 10, rl.Color{22, 27, 47, 255})
	rl.DrawText(c, i32(px), i32(y), 10, col)
}

// ---- 音 ----
sounds: [Snd]rl.Sound
audio_on: bool

load_sounds :: proc() {
	audio_on = rl.IsAudioDeviceReady()
	if !audio_on {
		return
	}
	for s in Snd {
		sounds[s] = rl.LoadSound(SND_FILE[s])
		rl.SetSoundVolume(sounds[s], 0.7)
	}
}

play :: proc(s: Snd) {
	if audio_on {
		rl.PlaySound(sounds[s])
	}
}
