// game.zig — 鬼ごっこの「動き」と「地形」を Zig で書いて wasm にしたもの。絵(スプライト)と画面は JS のまま。
// 数字は JS の game_defs.js が持ち、起動時に cfg 配列へ書き込む(数字の置き場所は1つだけ)。
//   cfg の並び: [0]世界幅 [1]世界高 [2..4]坂 k,min,max [5,6]速さ player,cpu [7]触れる距離 [8]固まる秒
//               [9]丘の数 [10]木の数 [11..]丘 x,y,H,s の繰り返し、その後ろに木 x,y,大きさ の繰り返し
const std = @import("std");
const R: f32 = std.math.pi / 180.0;

export var cfg: [512]f32 = undefined;
export var out: [32]f32 = undefined;          // JS が読む状態: 1人8個 × 2人 + [16]鬼 + [17]交代の回数
var ground: [1024 * 768]u32 = undefined;      // 草原の絵(RGBA)。bakeGround() で埋める

const Hill = struct { x: f32, y: f32, h: f32, s: f32 };
var hills: [16]Hill = undefined;
var trees: [48][3]f32 = undefined;
var nh: usize = 0;
var nt: usize = 0;
var ww: f32 = 960;
var wh: f32 = 640;
var slope_k: f32 = 2.5;
var slope_min: f32 = 0.45;
var slope_max: f32 = 1.6;
var speed = [2]f32{ 80, 74 };
var tag_dist: f32 = 13;
var freeze_t: f32 = 1.4;

const Actor = struct {
    x: f32, y: f32, yaw: f32 = 0, phase: f32 = 0, moving: bool = false, freeze: f32 = 0,
    oni_time: f32 = 0, dx: f32 = 0, dy: f32 = 0, think: f32 = 0, sp: f32 = 1,
};
var a: [2]Actor = undefined;   // 0 = あなた、1 = ともだち(CPU)
var oni: usize = 0;
var swaps: f32 = 0;

const Terrain = struct { h: f32, gx: f32, gy: f32 };
fn terrain(x: f32, y: f32) Terrain {
    var t = Terrain{ .h = 0, .gx = 0, .gy = 0 };
    for (hills[0..nh]) |o| {
        const dx = x - o.x;
        const dy = y - o.y;
        const v = o.h * @exp(-(dx * dx + dy * dy) / (2 * o.s * o.s));
        t.h += v;
        t.gx -= v * dx / (o.s * o.s);
        t.gy -= v * dy / (o.s * o.s);
    }
    return t;
}
export fn heightAt(x: f32, y: f32) f32 {
    return terrain(x, y).h;
}
// 進む向き(dx,dy: 長さ1)への速さの倍率。登りは小さく、下りは大きく
fn slopeSpeed(x: f32, y: f32, dx: f32, dy: f32) f32 {
    const t = terrain(x, y);
    return std.math.clamp(1 - slope_k * (t.gx * dx + t.gy * dy), slope_min, slope_max);
}
fn treeHit(x: f32, y: f32) bool {
    for (trees[0..nt]) |t| {
        const dy = (y - t[1]) * 1.4;
        if (@sqrt((x - t[0]) * (x - t[0]) + dy * dy) < 7 * t[2]) return true;
    }
    return false;
}

fn moveBy(i: usize, dx0: f32, dy0: f32, dt: f32) void {
    const p = &a[i];
    const n = @sqrt(dx0 * dx0 + dy0 * dy0);
    p.moving = n > 0.01 and p.freeze <= 0;
    if (!p.moving) return;
    const dx = dx0 / n;
    const dy = dy0 / n;
    p.sp = slopeSpeed(p.x, p.y, dx, dy);
    const d = speed[i] * p.sp * dt;
    const nx = p.x + dx * d;
    const ny = p.y + dy * d;
    const m: f32 = 14;
    if (!treeHit(nx, p.y)) p.x = std.math.clamp(nx, m, ww - m);
    if (!treeHit(p.x, ny)) p.y = std.math.clamp(ny, m + 20, wh - m);
    p.phase += d;
    p.yaw = @round(std.math.atan2(dx, dy) / R / 45) * 45;
}

// 鬼なら相手へ、逃げる側なら16方向から「相手から遠く・下りやすく・壁と木を避ける」方向を選ぶ(0.2秒ごと)
fn cpuDir(i: usize, dt: f32) [2]f32 {
    const p = &a[i];
    const o = a[1 - i];
    if (oni == i) return .{ o.x - p.x, o.y - p.y };
    p.think -= dt;
    if (p.think > 0) return .{ p.dx, p.dy };
    p.think = 0.2;
    var best: f32 = -1e9;
    var k: usize = 0;
    while (k < 16) : (k += 1) {
        const ang = @as(f32, @floatFromInt(k)) * 22.5 * R;
        const dx = @sin(ang);
        const dy = @cos(ang);
        const nx = p.x + dx * 40;
        const ny = p.y + dy * 40;
        var sc = @sqrt((nx - o.x) * (nx - o.x) + (ny - o.y) * (ny - o.y)) + slopeSpeed(p.x, p.y, dx, dy) * 18;
        const e = @min(@min(nx, ww - nx), @min(ny - 20, wh - ny));
        if (e < 50) sc -= (50 - e) * 4;
        if (treeHit(nx, ny) or treeHit(p.x + dx * 18, p.y + dy * 18)) sc -= 200;
        if (sc > best) {
            best = sc;
            p.dx = dx;
            p.dy = dy;
        }
    }
    return .{ p.dx, p.dy };
}

export fn init() void {
    ww = cfg[0];
    wh = cfg[1];
    slope_k = cfg[2];
    slope_min = cfg[3];
    slope_max = cfg[4];
    speed = .{ cfg[5], cfg[6] };
    tag_dist = cfg[7];
    freeze_t = cfg[8];
    nh = @intFromFloat(cfg[9]);
    nt = @intFromFloat(cfg[10]);
    for (0..nh) |i| hills[i] = .{ .x = cfg[11 + i * 4], .y = cfg[12 + i * 4], .h = cfg[13 + i * 4], .s = cfg[14 + i * 4] };
    const base = 11 + nh * 4;
    for (0..nt) |i| trees[i] = .{ cfg[base + i * 3], cfg[base + i * 3 + 1], cfg[base + i * 3 + 2] };
    a[0] = .{ .x = 480, .y = 520 };
    a[1] = .{ .x = 480, .y = 330 };
    oni = 0;
    swaps = 0;
    publish();
}

export fn update(dt: f32, ix: f32, iy: f32) void {
    for (&a) |*p| p.freeze = @max(0, p.freeze - dt);
    moveBy(0, ix, iy, dt);
    const c = cpuDir(1, dt);
    moveBy(1, c[0], c[1], dt);
    a[oni].oni_time += dt;
    const o = 1 - oni;
    const ddx = a[oni].x - a[o].x;
    const ddy = a[oni].y - a[o].y;
    if (a[oni].freeze <= 0 and @sqrt(ddx * ddx + ddy * ddy) < tag_dist) {
        oni = o;
        a[oni].freeze = freeze_t;
        a[1].think = 0;
        swaps += 1;
    }
    publish();
}

fn publish() void {
    for (a, 0..) |p, i| {
        out[i * 8 ..][0..8].* = .{ p.x, p.y, p.yaw, p.phase, if (p.moving) 1 else 0, p.freeze, p.oni_time, p.sp };
    }
    out[16] = @floatFromInt(oni);
    out[17] = swaps;
}

// 草原の絵: 傾きだけで明暗をつける(左上から光。等高線は引かない)
export fn bakeGround() [*]u32 {
    const w: usize = @intFromFloat(ww);
    const h: usize = @intFromFloat(wh);
    for (0..h) |y| for (0..w) |x| {
        const t = terrain(@floatFromInt(x), @floatFromInt(y));
        const lit = std.math.clamp(-(t.gx * 0.7 + t.gy * 0.7) * 4.5, -0.4, 0.35);
        const k = 1 + lit + t.h * 0.002;
        const r: u32 = @intFromFloat(@min(255, 95 * k));
        const g: u32 = @intFromFloat(@min(255, 174 * k));
        const b: u32 = @intFromFloat(@min(255, 82 * k));
        ground[y * w + x] = 0xff000000 | (b << 16) | (g << 8) | r;
    };
    return &ground;
}
