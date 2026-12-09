-- 漁の絵: かもめと跳ねる魚、船尾の網、船倉にたまる魚、残りの表示
local D = require("defs")
local fishing = require("fishing")
local F = {}
local lg, sin, cos, pi = love.graphics, math.sin, math.cos, math.pi
local W, X = D.world, D.fishing
local flying = {} -- 網から船倉へ跳ぶ魚

local SILVER = { { 0.80, 0.87, 0.92 }, { 0.60, 0.72, 0.82 }, { 0.92, 0.93, 0.86 }, { 0.52, 0.66, 0.70 } }

local function fish(x, y, a, size, c, alpha)
  local dx, dy = cos(a) * size, sin(a) * size
  lg.setColor(c[1], c[2], c[3], alpha or 1)
  lg.polygon("fill", x + dx, y + dy, x - dy * 0.4, y + dx * 0.4, x - dx * 0.8, y - dy * 0.8,
    x + dy * 0.4, y - dx * 0.4)
  lg.polygon("fill", x - dx * 0.7, y - dy * 0.7, x - dx * 1.45 - dy * 0.45, y - dy * 1.45 + dx * 0.45,
    x - dx * 1.45 + dy * 0.45, y - dy * 1.45 - dx * 0.45)
end

function F.reset() flying = {} end

local function netY(s) return 566 - 150 * math.min(1, s.netp or 0) end

function F.update(s, dt)
  if s.landed then
    for i = 1, 28 do
      flying[#flying + 1] = { t = -i * 0.02, to = 250 + math.random() * 200, c = SILVER[i % #SILVER + 1] }
    end
  end
  for i = #flying, 1, -1 do
    flying[i].t = flying[i].t + dt
    if flying[i].t > 0.8 then table.remove(flying, i) end
  end
end

-- 漁場の目印: かもめと、跳ねる魚(船の後ろに描く)
function F.sea(s)
  if not s.fishing then return end
  lg.setLineWidth(2)
  for i = 1, 5 do
    local a = s.t * (0.5 + i * 0.07) + i * 2.1
    local x, y = 150 + cos(a) * (70 + i * 14), 220 + sin(a) * 26 + i * 12
    local flap = sin(s.t * 6 + i) * 4
    lg.setColor(0.96, 0.96, 0.98, 0.9)
    lg.line(x - 10, y - flap, x, y + 2, x + 10, y - flap)
  end
  for i = 0, 2 do
    local u = (s.t * 0.45 + i / 3) % 1
    if u < 0.45 then
      local k = u / 0.45
      fish(20 + i * 55 + k * 46, 505 - sin(k * pi) * 40, (k - 0.5) * 2.2, 8, SILVER[i + 1])
    end
  end
  lg.setLineWidth(1)
end

-- 船倉の魚の山(船員より後ろ)
function F.hold(s)
  local load = s.fish or 0
  if load <= 0 then return end
  local function heap(x0, w, h, n, seed)
    for i = 1, n do
      local u, v = (i * 0.618 + seed) % 1, (i * 0.7549 + seed) % 1
      local top = h * (0.55 + 0.45 * sin(pi * u))
      local flop = v > 0.9 and sin(s.t * 9 + i) * 0.35 or 0
      fish(x0 + u * w, W.holdY - 2 - v * top, (i % 2 == 0 and 0 or pi) + sin(i * 1.7) * 0.4 + flop,
        7, SILVER[i % #SILVER + 1])
    end
  end
  heap(248, 480, 14 + 92 * load, math.floor(330 * load), 0)
  if load > 0.45 then
    local k = (load - 0.45) / 0.55
    heap(792, 230, 8 + 40 * k, math.floor(110 * k), 0.37)
  end
end

-- 船尾の網(船の変形の中で)
function F.net(s)
  lg.setLineWidth(2)
  if not s.fishing then
    if s.stage > 1 and s.trip.fishing or (s.stage == 1 and (s.fish or 0) > 0) then
      lg.setColor(0.72, 0.62, 0.42) -- たたんだ網
      for i = 0, 3 do lg.ellipse("line", 238 + i * 5, W.deckY - 6, 10, 6) end
    end
  else
    local y, k = netY(s), math.min(1, s.netp or 0)
    local x = 72 + sin(s.t * 1.7) * 5
    lg.setColor(0.85, 0.74, 0.5)
    lg.line(236, W.deckY - 22, 132, 396, x, y - 30)
    for i = -3, 3 do
      lg.line(x, y - 30, x + i * 15, y + 8, x + i * 6, y + 34)
    end
    for j = 0, 2 do
      local yy, w = y - 4 + j * 14, 40 - j * 7
      lg.line(x - w, yy, x - w / 2, yy + 5, x + w / 2, yy + 5, x + w, yy)
    end
    for i = 1, math.floor(4 + 26 * k) do
      fish(x + sin(i * 2.4) * (8 + (i % 5) * 5), y + 14 - (i % 7) * 4 * k,
        i + sin(s.t * 8 + i) * 0.5, 6, SILVER[i % #SILVER + 1])
    end
  end
  for _, f in ipairs(flying) do
    if f.t > 0 then
      local k = f.t / 0.8
      local x = 80 + (f.to - 80) * k
      fish(x, 420 + 140 * k * k - sin(k * pi) * 130, k * 5, 7, f.c)
    end
  end
  lg.setLineWidth(1)
end

-- 画面の上: 船倉の量と引き返しの案内
function F.hud(s, text)
  if s.stage > 1 and s.trip.fishing then
    local x, y, w = 440, 118, 400
    lg.setColor(0.04, 0.05, 0.09, 0.6)
    lg.rectangle("fill", x - 12, y - 6, w + 24, s.fishing and 52 or 34, 8, 8)
    lg.setColor(0, 0, 0, 0.45)
    lg.rectangle("fill", x + 90, y + 4, 220, 10, 5, 5)
    lg.setColor(0.75, 0.86, 0.95)
    if s.fish > 0.02 then lg.rectangle("fill", x + 90, y + 4, 220 * s.fish, 10, 5, 5) end
    text("船倉の魚", x, y, 16, nil, "left", 90)
    text(fishing.count(s.fish) .. "匹", x + 316, y, 16, nil, "right", 84)
    if s.fishing then
      text("R で網を上げて帰る ・ 積むほど沈んで水が入る", x, y + 24, 12, { 1, 0.9, 0.6 }, "center", w)
    end
  end
  if (s.fishMsgT or 0) > 0 then
    text(s.fishMsg, 340, 178, 28, { 1, 0.9, 0.55, math.min(1, s.fishMsgT * 3) }, "center", 600)
  end
  lg.setColor(1, 1, 1)
end

return F
