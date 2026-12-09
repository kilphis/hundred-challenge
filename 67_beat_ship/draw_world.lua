-- 空・海・船の断面・天気
local D = require("defs")
local G = {}
local lg, sin, cos = love.graphics, math.sin, math.cos
local W = D.world
local react = require("react")
local grow = require("grow")
local PIVOT_X, PIVOT_Y, SEA = 640, 500, 505
local HULL = { 130,400, 215,440, 1085,440, 1215,385, 1150,520, 1060,610, 980,630, 330,630, 230,600, 160,510 }
local grad, triangles, drops
local WOOD, DARK = { 0.45, 0.27, 0.15 }, { 0.24, 0.14, 0.09 }

-- 船の揺れの変換をかける
function G.pushShip(s)
  lg.push()
  lg.translate(PIVOT_X, PIVOT_Y + sin(s.t * 1.3) * s.cur.roll * 90 + s.fish * D.fishing.sink) -- 積むほど沈む
  lg.rotate(s.roll)
  lg.translate(-PIVOT_X, -PIVOT_Y)
end

function G.sky(s)
  local c = s.cur
  grad = grad or lg.newMesh(4, "fan", "stream")
  local t, b = c.top, c.bottom
  grad:setVertices({
    { 0, 0, 0, 0, t[1], t[2], t[3], 1 }, { 1280, 0, 0, 0, t[1], t[2], t[3], 1 },
    { 1280, SEA, 0, 0, b[1], b[2], b[3], 1 }, { 0, SEA, 0, 0, b[1], b[2], b[3], 1 } })
  lg.setColor(1, 1, 1)
  lg.draw(grad)
  -- 太陽(嵐では隠れる)
  local sunY = s.stage == 5 and 330 or (s.stage == 3 and 300 or 110)
  s.sunY = s.sunY and s.sunY + (sunY - s.sunY) * 0.01 or sunY
  for i = 3, 1, -1 do
    lg.setColor(1, 0.92, 0.65, (1 - c.rain) * (i == 1 and 0.95 or 0.12))
    lg.circle("fill", 1130, s.sunY, 22 + i * i * 6 - 6)
  end
  -- 雲
  local shade = 0.95 - c.rain * 0.72
  for i = 1, 7 do
    local x = (i * 233 - s.t * (8 + c.wind * 40) * (1 + i % 3 * 0.3)) % 1600 - 160
    local y = 60 + (i * 71) % 190
    lg.setColor(shade, shade, shade + 0.04, 0.35 + c.rain * 0.4)
    lg.ellipse("fill", x, y, 70 + c.rain * 60, 17 + c.rain * 12)
    lg.ellipse("fill", x + 35, y - 11, 42 + c.rain * 30, 18 + c.rain * 10)
  end
  -- 稲妻
  if s.flash > 0.5 and s.boltX then
    lg.setColor(0.95, 0.97, 1, s.flash)
    lg.setLineWidth(3)
    local x = s.boltX
    lg.line(x, 0, x - 24, 90, x + 8, 100, x - 30, 220, x - 4, 228, x - 26, 330)
    lg.setLineWidth(1)
  end
  -- 風向きの矢印
  lg.push()
  lg.translate(1130, 220)
  lg.rotate(c.windDir)
  lg.setColor(1, 1, 1, 0.8)
  local len = 24 + c.wind * 40
  lg.setLineWidth(3 + c.wind * 3)
  lg.line(-len, 0, len, 0)
  lg.polygon("fill", len + 16, 0, len - 2, -11, len - 2, 11)
  lg.setLineWidth(1)
  lg.pop()
end

function G.sea(s, base, amp, len, spd, light, alpha)
  local c = s.cur.sea
  lg.setColor(c[1] * light, c[2] * light, c[3] * light, alpha)
  local a = amp * (0.5 + s.cur.roll * 18)
  local function y(x)
    local u = x + s.dist * 160 * spd / 40
    return base + sin(u / len + s.t * spd / 30) * a + sin(u / (len * 0.43) - s.t) * a * 0.4
  end
  local px, py = 0, y(0)
  for x = 20, 1280, 20 do
    local ny = y(x)
    lg.polygon("fill", px, py, x, ny, x, 720, px, 720)
    px, py = x, ny
  end
end

local function sail(s)
  local wy = math.abs(cos(s.yard))
  local half = 130 * (0.3 + 0.7 * wy)
  local bottom = 340
  local top = bottom - 40 - s.sail * 200
  local skew = sin(s.yard) * 22
  local snap, shine = react.sail()
  local belly = math.min(88, math.max(4, 8 + s.cur.wind * s.sail * 40 * (1 + 0.08 * sin(s.t * 5)) + snap))
  local gold = grow.heat("halyard")
  local x = 640
  local curve = love.math.newBezierCurve(
    x + half * 0.92, bottom + skew * 0.5, x + belly, bottom + 18 + belly * 0.4, x - half * 0.92, bottom - skew * 0.5)
  local pts = { x - half, top - skew, x + half, top + skew, x + half + belly, (top + bottom) / 2 }
  for _, v in ipairs(curve:render(3)) do pts[#pts + 1] = v end
  pts[#pts + 1] = x - half + belly * 0.5
  pts[#pts + 1] = (top + bottom) / 2
  local ok, tris = pcall(love.math.triangulate, pts)
  lg.setColor(0.93 + 0.07 * (gold + shine), 0.89 - 0.09 * gold + 0.11 * shine, 0.78 - 0.45 * gold + 0.22 * shine)
  if ok then for _, t in ipairs(tris) do lg.polygon("fill", t) end end
  lg.setColor(0.6 + 0.4 * gold, 0.52 + 0.45 * gold, 0.4 + 0.3 * gold, 0.5 + 0.5 * gold)
  for i = -2, 2 do
    local u = i / 3
    lg.line(x + u * half, top + u * skew, x + u * half + belly, (top + bottom) / 2, x + u * half * 0.92, bottom)
  end
  lg.setColor(DARK)
  lg.setLineWidth(8)
  lg.line(x - half - 12, top - skew, x + half + 12, top + skew)
  lg.setLineWidth(1.5)
  lg.setColor(0.82, 0.72, 0.5)
  lg.line(x - half * 0.92, bottom - skew * 0.5, 290, W.deckY)       -- 帆桁の引き綱
  lg.line(x + half * 0.92, bottom + skew * 0.5, 900, W.deckY)
  local rope = {}                                                    -- 帆を上げる綱
  for i = 0, 16 do
    local u = i / 16
    rope[#rope + 1] = 664 + (x + 10 - 664) * u + react.ropeShake(u)
    rope[#rope + 1] = W.deckY - 6 + (top - W.deckY + 6) * u
  end
  lg.line(rope)
  lg.setLineWidth(1)
end

local function mast(s)
  lg.setColor(0.8, 0.7, 0.5, 0.7)
  lg.line(640, 62, 150, 402)
  lg.line(640, 62, 1210, 387)
  lg.setColor(DARK)
  lg.setLineWidth(14)
  lg.line(640, W.holdY + 40, 640, 58)
  lg.setLineWidth(1)
  sail(s)
  local flap = sin(s.t * 7) * 5
  local g = grow.heat("halyard")
  lg.setColor(0.85 + 0.15 * g, 0.2 + 0.6 * g, 0.15)
  lg.polygon("fill", 644, 52, 644 + 24 + s.cur.wind * 30, 62 + flap, 644, 70)
  lg.setColor(DARK)
  lg.rectangle("fill", 656, W.deckY - 12, 18, 12)
end

function G.hull(s)
  triangles = triangles or love.math.triangulate(HULL)
  lg.setColor(WOOD)
  for _, t in ipairs(triangles) do lg.polygon("fill", t) end
  -- 船倉の内側
  lg.setColor(0.30, 0.19, 0.13)
  lg.polygon("fill", 215,456, 1085,456, 1120,500, 1045,590, 985,606, 335,606, 240,585, 195,505)
  lg.setColor(0.22, 0.13, 0.09)
  for x = 260, 1060, 80 do lg.rectangle("fill", x, 456, 8, 150) end
  -- 樽と木箱
  for i, x in ipairs({ 290, 340, 400, 1010 }) do
    lg.setColor(0.52, 0.33, 0.17)
    local hop = react.lift(x) * 1.5
    lg.rectangle("fill", x - 20, W.holdY - 40 + i % 2 * 6 + hop, 40, 40 - i % 2 * 6, 9, 9)
    lg.setColor(DARK)
    lg.line(x - 20, W.holdY - 28 + hop, x + 20, W.holdY - 28 + hop)
    lg.line(x - 20, W.holdY - 12 + hop, x + 20, W.holdY - 12 + hop)
  end
  lg.setColor(DARK)
  lg.rectangle("fill", 230, W.holdY, 850, 7)
  lg.setLineWidth(5)
  lg.polygon("line", HULL)
  -- 甲板と手すり
  -- 板は1枚ずつ(踏み鳴らしで波打つ)
  for _, span in ipairs({ { 215, W.ladderX - 22 }, { W.ladderX + 22, 1085 } }) do
    for x = span[1], span[2] - 1, 24 do
      local w = math.min(24, span[2] - x)
      local dy = react.lift(x + w / 2)
      lg.setColor(DARK)
      lg.rectangle("fill", x, W.deckY + dy, w - (dy < -1 and 2 or 0), 11)
      if dy < -1 then
        lg.setColor(1, 0.8, 0.45, -dy / 14)
        lg.rectangle("fill", x, W.deckY + dy, w - 2, 3)
      end
    end
  end
  lg.setColor(DARK)
  lg.setLineWidth(2)
  for x = 230, 1080, 50 do lg.line(x, W.deckY + react.lift(x), x, W.deckY - 26 + react.lift(x)) end
  local rail = {}
  for x = 215, 1085, 30 do rail[#rail + 1] = x; rail[#rail + 1] = W.deckY - 26 + react.lift(x) end
  lg.line(rail)
  -- 梯子
  lg.setColor(0.78, 0.6, 0.35)
  lg.setLineWidth(3)
  lg.line(W.ladderX - 13, W.deckY - 8, W.ladderX - 13, W.holdY)
  lg.line(W.ladderX + 13, W.deckY - 8, W.ladderX + 13, W.holdY)
  for y = W.deckY + 8, W.holdY - 6, 17 do lg.line(W.ladderX - 13, y, W.ladderX + 13, y) end
  lg.setLineWidth(1)
  mast(s)
end

-- 巻き上げ機・錨・ポンプ。spin は回転角、stroke は -1..1
function G.gear(s, spin, stroke)
  local x = D.stations.capstan.x
  lg.setColor(DARK)
  lg.polygon("fill", x - 17, W.deckY, x - 11, W.deckY - 34, x + 11, W.deckY - 34, x + 17, W.deckY)
  lg.setColor(0.75, 0.55, 0.28)
  lg.setLineWidth(5)
  for i = 0, 1 do
    local a = spin + i * math.pi / 2
    local dx, dy = cos(a) * 46, sin(a) * 9
    lg.line(x - dx, W.deckY - 36 - dy, x + dx, W.deckY - 36 + dy)
  end
  -- 錨と鎖
  local jx, jy = react.anchor()
  local ax, ay = 1232 + jx, 450 + s.anchor * 245 + jy
  lg.setColor(0.2, 0.22, 0.26)
  lg.setLineWidth(1.5)
  lg.line(x + 12, W.deckY - 24, 1200, 392)
  for y = 392, ay - 24, 9 do
    lg.ellipse("line", 1200 + (ax - 1200) * (y - 392) / (ay - 370), y, 2.5, 5)
  end
  lg.setLineWidth(5)
  lg.line(ax, ay - 24, ax, ay + 14)
  lg.line(ax - 10, ay - 15, ax + 10, ay - 15)
  lg.arc("line", "open", ax, ay - 3, 18, 0.35, math.pi - 0.35)
  -- ポンプと、舷側へ抜ける排水管
  local px = D.stations.pump.x
  local out = D.react.pipe
  lg.setColor(0.28, 0.30, 0.35)
  lg.line(px, W.deckY + 24, out.outX, out.outY)
  lg.setColor(0.35, 0.37, 0.42)
  lg.rectangle("fill", px - 9, W.deckY + 24, 18, W.holdY - W.deckY - 24, 3, 3)
  lg.setColor(0.75, 0.55, 0.28)
  lg.line(px - 34, W.deckY + 36 + stroke * 14, px + 34, W.deckY + 36 - stroke * 14)
  lg.setLineWidth(1)
end

-- 船倉の水(船員の手前に半透明で)
function G.flood(s)
  if s.flood < 0.005 then return end
  local top = 606 - s.flood * 100
  local function edge(y) -- 船倉の左右の壁
    local k = math.max(0, (y - 505) / 100)
    return 196 + k * 120, 1116 - k * 120
  end
  local l, r = edge(top)
  local pts = {}
  for i = 0, 30 do
    local x = l + (r - l) * i / 30
    pts[#pts + 1] = { x, top + sin(x / 45 + s.t * 3) * 3 + s.roll * -(x - 640) * 0.8 }
  end
  lg.setColor(0.25, 0.62, 0.75, 0.55)
  for i = 1, #pts - 1 do
    local a, b = pts[i], pts[i + 1]
    local xa = math.min(math.max(a[1], 316), 996)
    local xb = math.min(math.max(b[1], 316), 996)
    lg.polygon("fill", a[1], a[2], b[1], b[2], xb, 606, xa, 606)
  end
end

function G.rain(s)
  if s.cur.rain > 0.05 then
    lg.setColor(0.75, 0.82, 0.95, 0.4 * s.cur.rain)
    if not drops then
      drops = {}
      for i = 1, 260 do drops[i] = { love.math.random() * 1360, love.math.random() * 760 } end
    end
    for _, p in ipairs(drops) do
      local y = (p[2] + s.t * 900) % 760 - 40
      local x = (p[1] - y * 0.35 - s.t * 120) % 1360 - 40
      lg.line(x, y, x - 8, y + 22)
    end
  end
  if s.flash > 0 then
    lg.setColor(0.9, 0.93, 1, s.flash * 0.22)
    lg.rectangle("fill", 0, 0, 1280, 720)
  end
end

return G
