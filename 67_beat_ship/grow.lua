-- 連続ピタリで育つ: 持ち場の道具が熱を持ち、叩いていない間も姿が変わる。数値は defs の D.react.grow
local D = require("defs")
local music = require("music")
local G = {}
local lg, sin, cos, pi = love.graphics, math.sin, math.cos, math.pi
local W, X = D.world, D.react.grow
local heat, lv, up, clock = {}, {}, {}, 0

function G.reset() heat, lv, up, clock = {}, {}, {}, 0 end

local function streak(id)
  if G.demo then return G.demo.id == id and G.demo.n or 0 end -- --shot --streak 用
  return music.streak(id)
end

local function target(id)
  local n, l = streak(id), 0
  for i, step in ipairs(X.steps) do if n >= step then l = i end end
  return l / #X.steps, l
end

function G.heat(id) return heat[id] or 0 end

-- 叩いた反応の倍率
function G.boost(id) return 1 + X.boost * target(id) end

function G.update(dt)
  clock = clock + dt
  for _, id in ipairs(D.order) do
    local to, l = target(id)
    local h = heat[id] or 0
    if l > (lv[id] or 0) then up[id] = 1 end -- 段が上がった
    lv[id] = l
    heat[id] = G.demo and to or h + (to - h) * math.min(1, dt * (to > h and X.rise or X.fall))
    up[id] = math.max(0, (up[id] or 0) - dt / X.burst)
  end
end

-- 熱の色: 赤 → 橙 → 金
local function hot(h, a)
  lg.setColor(1, 0.25 + 0.65 * h, 0.1 + 0.35 * h, a)
end

local function glowLine(h, pts, width)
  local a = math.min(1, h * 2.5)
  hot(h, a * 0.3)
  lg.setLineWidth(width * 3)
  lg.line(pts)
  hot(h, a)
  lg.setLineWidth(width)
  lg.line(pts)
end

-- (x,y) のまわり w の幅から立ちのぼる粒。時刻だけで決まる
local function embers(x, y, w, n, rise, r, g, b)
  for i = 1, n do
    local u = (clock * (0.7 + i % 3 * 0.2) + i * 0.618) % 1
    lg.setColor(r, g, b, 1 - u)
    lg.circle("fill", x + ((i * 0.377) % 1 - 0.5) * w + sin(u * 6 + i) * 6, y - u * rise, 2.6 * (1 - u * 0.5))
  end
end

local DRAW = {}

function DRAW.capstan(h, s)
  local x, y = D.stations.capstan.x, W.deckY - 36
  local ax, ay = 1232, 450 + s.anchor * 245
  glowLine(h, { x + 12, W.deckY - 24, 1200, 392, ax, ay - 24 }, 2 + 3 * h)
  hot(h, h * 0.45)
  lg.circle("fill", x, y, 12 + 14 * h + sin(clock * 9) * 2)
  if h > 0.5 then embers(x, y, 90, 14, 70, 1, 0.7, 0.25) end
  if h > 0.85 then
    glowLine(h, { ax, ay - 24, ax, ay + 14 }, 5)
    embers(1202, 394, 20, 8, 50, 1, 0.85, 0.4)
  end
end

function DRAW.halyard(h, s)
  local top = 300 - s.sail * 200
  glowLine(h, { 664, W.deckY - 6, 650, top }, 1.5 + 2.5 * h)
  if h <= 0.85 then return end
  for i = 1, 22 do -- 帆のきらめき
    local u = (clock * 0.8 + i * 0.618) % 1
    local x, y = 520 + (i * 73) % 250, top + (i * 47) % math.max(40, 340 - top)
    local a, r = sin(u * pi), 3 + 7 * sin(u * pi)
    lg.setColor(1, 0.98, 0.8, a)
    lg.setLineWidth(1.5)
    lg.line(x - r, y, x + r, y)
    lg.line(x, y - r, x, y + r)
  end
end

-- 最大段の水の弧 { 横の速さ, 上向きの速さ, 太さ }
local ARCS = { { 52, 280, 2.5 }, { 76, 220, 2 }, { 98, 150, 1.5 } }
local FALL, SEA = 620, 506

local function arcs(x0, y0)
  for i, a in ipairs(ARCS) do
    local vx, vy = a[1], a[2]
    local T = (vy + math.sqrt(vy * vy + 2 * FALL * (SEA - y0))) / FALL -- 着水までの秒
    local function at(u) local t = u * T; return x0 + vx * t, y0 - vy * t + FALL / 2 * t * t end
    local pts = {}
    for j = 0, 24 do pts[#pts + 1], pts[#pts + 2] = at(j / 24) end
    lg.setColor(0.75, 0.93, 1, 0.45)
    lg.setLineWidth(a[3])
    lg.line(pts)
    lg.setColor(1, 1, 1, 0.95) -- 弧を流れる光
    lg.setLineWidth(a[3] + 0.5)
    for k = 0, 2 do
      local u = (clock * 1.3 + k / 3 + i * 0.21) % 1
      local x1, y1 = at(u)
      local x2, y2 = at(math.min(1, u + 0.07))
      lg.line(x1, y1, x2, y2)
    end
    local ring = (clock * 1.8 + i * 0.33) % 1 -- 着水の波紋
    lg.setColor(0.9, 0.97, 1, 0.8 * (1 - ring))
    lg.setLineWidth(1.5)
    lg.ellipse("line", x0 + vx * T, SEA, 3 + 14 * ring, 1 + 4 * ring)
  end
end

function DRAW.pump(h)
  local px, P = D.stations.pump.x, D.react.pipe
  local a = math.min(1, h * 2.5)
  lg.setColor(0.4, 0.8, 1, a * 0.8)
  lg.setLineWidth(2 + 4 * h)
  lg.line(px, W.holdY - 6, px, W.deckY + 24, P.outX, P.outY)
  for i = 0, h > 0.85 and -1 or 17 do -- 出口から出続ける水(最大段は弧に替わる)
    local u = ((clock * 1.6 + i / 18) % 1) * 0.5
    lg.setColor(0.7, 0.92, 1, a * (1 - u))
    lg.circle("fill", P.outX + (60 + 110 * h) * u, P.outY - 60 * h * u + 420 * u * u, 1.5 + 3 * h)
  end
  if h > 0.5 then embers(px, W.holdY - 20, 70, 12, 60, 0.6, 0.9, 1) end
  if h > 0.85 then arcs(P.outX, P.outY) end
end

-- 手すりの柱に灯がともり、熱が上がるほど遠くまで広がる
function DRAW.stomp(h, _, lift)
  local cx, reach = D.stations.stomp.x, h * 720
  for x = 230, 1080, 50 do
    local near = math.min(1, (reach - math.abs(x - cx)) / 60)
    if near > 0 then
      local y = W.deckY - 31 + lift(x)
      local flick = 0.85 + 0.15 * sin(clock * 11 + x)
      lg.setColor(1, 0.7, 0.25, 0.28 * near * flick)
      lg.circle("fill", x, y, 8 + 9 * h)
      lg.setColor(1, 0.92, 0.55, near)
      lg.circle("fill", x, y, 4)
    end
  end
  if h > 0.85 then embers(cx, W.deckY, 280, 24, 90, 1, 0.82, 0.4) end
end

local CENTER = { capstan = { 990, 404 }, halyard = { 645, 240 }, pump = { 870, 490 }, stomp = { 370, 420 }, net = { 235, 415 } }

function DRAW.net(h) -- 引き綱が熱を持つ
  glowLine(h, { 236, W.deckY - 22, 132, 396, 76, 470 }, 3)
end

-- 船の変形の中で呼ぶ。lift は甲板の浮き(react.lift)
function G.draw(s, lift)
  for _, id in ipairs(D.order) do
    local h = heat[id] or 0
    if h > 0.02 then DRAW[id](h, s, lift) end
    local u = up[id] or 0
    if u > 0 then -- 段が上がった瞬間の放射
      local c, k = CENTER[id], 1 - u
      lg.setColor(1, 0.9, 0.5, u)
      lg.setLineWidth(2 + 4 * u)
      for i = 0, 13 do
        local a = i * pi / 7
        local r1, r2 = 30 + 90 * k, 55 + 130 * k
        lg.line(c[1] + cos(a) * r1, c[2] + sin(a) * r1, c[1] + cos(a) * r2, c[2] + sin(a) * r2)
      end
    end
  end
  lg.setLineWidth(1)
end

return G
