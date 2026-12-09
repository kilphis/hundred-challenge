-- 画面下の拍の輪。持ち場ごとに絵が違う(割り当てと大きさは defs の D.ring)
local D = require("defs")
local music = require("music")
local R = {}
local lg = love.graphics
local sin, cos, pi, max, abs = math.sin, math.cos, math.pi, math.max, math.abs
local TAU = pi * 2
local disc

local function col(c, a) lg.setColor(c[1], c[2], c[3], a) end
local GOLD, PALE, WHITE = { 1, 0.8, 0.39 }, { 0.75, 0.88, 1 }, { 1, 0.98, 0.92 }

-- 中心が濃く縁が透明な丸。rx, ry でつぶすと横一文字の光にもなる
local function glow(x, y, rx, c, a, ry)
  if not disc then
    local v = { { 0, 0, 0, 0, 1, 1, 1, 0.8 } }
    for i = 0, 48 do v[#v + 1] = { cos(i / 48 * TAU), sin(i / 48 * TAU), 0, 0, 1, 1, 1, 0 } end
    disc = lg.newMesh(v, "fan", "static")
  end
  col(c, a or 1)
  lg.draw(disc, x, y, 0, rx, ry or rx)
end

local function circle(r, w, c, a)
  lg.setLineWidth(w)
  col(c, a)
  lg.circle("line", 0, 0, r, 64)
end

local function ray(a, r0, r1, w, c, alpha)
  lg.setLineWidth(w)
  col(c, alpha)
  lg.line(cos(a) * r0, sin(a) * r0, cos(a) * r1, sin(a) * r1)
end

-- k: 次の拍までの位置 0..1、hit: 拍の直後 1→0、n: 何打目か
local STYLE = {}

function STYLE.arc(k, hit) -- 灯りの弧
  local r, down = 40, pi / 2
  circle(r, 1, WHITE, 0.15)
  for _, s in ipairs({ 1, -1 }) do
    for i = 0, 29 do
      local f = k - i * 0.008
      if f < 0 then break end
      local a = down + s * f * pi
      lg.setLineWidth(5 * (1 - i / 30))
      col(GOLD, (1 - i / 30) * 0.6)
      lg.arc("line", "open", 0, 0, r, a - 0.05, a + 0.05, 4)
    end
    glow(cos(down + s * k * pi) * r, sin(down + s * k * pi) * r, 9, WHITE)
  end
  ray(-down, r - 5, r + 5, 2, WHITE, 0.7)
  glow(0, 0, 14 + hit * 26, GOLD)
  if hit > 0 then glow(0, 0, 40 + (1 - hit) * 150, WHITE, hit, 2 + hit * 4) end
end

function STYLE.compass(k, hit) -- 真鍮の羅針盤
  local r, rot = 24 + (1 - k) * 42, (1 - k * k) * 1.6
  circle(24, 2, GOLD, 0.8)
  circle(19, 0.7, GOLD, 0.4)
  for i = 0, 7 do ray(i * TAU / 8, 25, 29, 1.5, GOLD, 0.55) end
  for i = 0, 31 do
    ray(i * TAU / 32 + rot, r, r + (i % 4 == 0 and 10 or 4), i % 4 == 0 and 2 or 1, GOLD, 0.25 + k * 0.7)
  end
  glow(0, 0, 10 + hit * 14, GOLD)
  if hit <= 0 then return end
  col(WHITE, hit * 0.9)
  for i = 0, 7 do
    local a, len, half = i * TAU / 8, (i % 2 == 1 and 22 or 52) * (1.2 - hit * 0.5), 6 * hit
    lg.polygon("fill", cos(a) * len, sin(a) * len, cos(a + pi / 2) * half, sin(a + pi / 2) * half,
      cos(a - pi / 2) * half, sin(a - pi / 2) * half)
  end
end

function STYLE.swell(k, hit) -- 低音のうねり
  for i = 0, 2 do
    local f = k - i * 0.09
    if f >= 0 then circle(22 + (1 - f * f) * 60, 2.2 - i * 0.6, PALE, (0.15 + f * 0.7) / (i + 1)) end
  end
  local amp = 9 * max(0, 1 - k * 2.2) ^ 2
  for j = 0, 2 do
    local pts = {}
    for i = 0, 90 do
      local a = i / 90 * TAU
      local r = 22 + amp * sin(a * (3 + j) + k * 40 + j * 2) + j * amp * 0.8
      pts[#pts + 1], pts[#pts + 2] = cos(a) * r, sin(a) * r
    end
    lg.setLineWidth(j == 0 and 2.5 or 1)
    col(j == 0 and WHITE or PALE, j == 0 and 0.9 or 0.45)
    lg.line(pts)
  end
  glow(0, 0, 14 + hit * 30, PALE)
end

function STYLE.crowd(k, hit, n) -- 大勢の灯
  for i = 0, 23 do
    local jit = sin(i * 12.9 + n * 3.1)
    local a = i / 24 * TAU + k * 0.7 + jit * 0.15 * (1 - k)
    local r = 20 + (1 - k * k) * (40 + jit * 20)
    for t = 0, 3 do
      glow(cos(a - t * 0.05) * (r + t * 3 * k), sin(a - t * 0.05) * (r + t * 3 * k), 6 - t, GOLD)
    end
  end
  if hit > 0 then
    for i = 0, 23 do
      local r = 20 + (1 - hit * hit) * (50 + 30 * abs(sin(i * 7.7)))
      ray(i / 24 * TAU + 0.13, r, r + 14 * hit, 2 * hit, WHITE, hit)
    end
  end
  circle(20, 1.5, WHITE, 0.35 + hit * 0.6)
  glow(0, 0, 8 + hit * 34, GOLD)
end

function R.draw(id)
  local C, period = D.ring, D.stations[id].period
  local b, p = music.beatPhase(id)
  local k = (b % period + p) / period
  local hit = max(0, 1 - k * period * music.beatLen(id) / C.flash)
  lg.push("all")
  lg.translate(C.x, C.y)
  lg.setColor(0.03, 0.04, 0.08, 0.72)
  lg.circle("fill", 0, 0, C.back, 64)
  lg.scale(C.scale)
  lg.setBlendMode("add")
  STYLE[C.style[id]](k, hit, math.floor(b / period))
  lg.pop()
end

return R
