-- 船体・甲板・船倉・浸水。手前の舷は切り取って船倉を見せる
local V = require("view")
local D = require("defs")
local H = {}
local lg, sin = love.graphics, math.sin
local WOOD, DARK = { 0.45, 0.27, 0.15 }, { 0.24, 0.14, 0.09 }
-- 甲板の輪郭 {x, 半幅}
local OUT = { {150,75}, {235,112}, {400,130}, {600,134}, {850,128}, {1000,106}, {1100,66}, {1190,0} }
local KEEL, FLOOR = -190, D.world.deckY - D.world.holdY
H.floorH = FLOOR

-- 高さ h で切った輪郭の i 番目。side: 1=手前 -1=奥
local function pt(i, h, side)
  local o = OUT[i]
  local t = h / KEEL
  local bx = 660 + (o[1] - 660) * 0.86
  return { o[1] + (bx - o[1]) * t, h, side * o[2] * (1 - 0.4 * t) }
end

local function quad(i, h0, h1, side, color)
  lg.setColor(color)
  V.poly("fill", { pt(i, h0, side), pt(i + 1, h0, side), pt(i + 1, h1, side), pt(i, h1, side) })
end

local function ring(h)
  local r = {}
  for i = 1, #OUT do r[#r + 1] = pt(i, h, -1) end
  for i = #OUT - 1, 1, -1 do r[#r + 1] = pt(i, h, 1) end
  return r
end

local function stern(color)
  lg.setColor(color)
  V.poly("fill", { pt(1, 0, -1), pt(1, 0, 1), pt(1, KEEL, 1), pt(1, KEEL, -1) })
end

-- 奥の舷の内側と船倉の床
function H.inside()
  if V.yaw >= 0 then stern({ 0.27, 0.17, 0.11 }) end
  for i = 1, #OUT - 1 do quad(i, 0, KEEL, -1, { 0.30, 0.19, 0.13 }) end
  lg.setColor(0.2, 0.12, 0.08)
  lg.setLineWidth(6)
  for i = 2, #OUT - 1 do V.poly("path", { pt(i, 0, -1), pt(i, FLOOR, -1) }) end
  lg.setColor(0.36, 0.23, 0.14)
  V.poly("fill", ring(FLOOR))
  lg.setLineWidth(1)
  lg.setColor(0.24, 0.15, 0.09)
  for z = -60, 60, 30 do V.poly("path", { { 235, FLOOR, z }, { 1080, FLOOR, z } }) end
end

function H.water(s)
  if s.flood < 0.005 then return end
  local h = FLOOR + s.flood * 90
  lg.setColor(0.25, 0.62, 0.75, 0.6)
  V.poly("fill", ring(h))
  lg.setColor(0.8, 0.95, 1, 0.3)
  for i = 1, 14 do
    local x, z = 240 + (i * 197) % 820, -50 + (i * 53) % 140
    local w = 14 + sin(s.t * 3 + i) * 6
    V.poly("path", { { x - w, h + 1, z }, { x + w, h + 1, z } })
  end
end

-- 水の切り口(船員の脚の手前)
function H.waterFace(s)
  if s.flood < 0.005 then return end
  local h = FLOOR + s.flood * 90
  for i = 2, #OUT - 2 do quad(i, h, FLOOR, 1, { 0.25, 0.62, 0.75, 0.45 }) end
end

-- 手前の舷: 船倉の床より下と、船首・船尾の端だけ残す
function H.nearSide()
  for i = 1, #OUT - 1 do
    local full = i == 1 or i == #OUT - 1
    quad(i, full and 0 or FLOOR, KEEL, 1, WOOD)
  end
  if V.yaw < 0 then stern(WOOD) end
  lg.setColor(DARK)
  lg.setLineWidth(5)
  for i = 2, #OUT - 2 do V.poly("path", { pt(i, FLOOR, 1), pt(i + 1, FLOOR, 1) }) end
  for i = 1, #OUT - 1 do V.poly("path", { pt(i, KEEL, 1), pt(i + 1, KEEL, 1) }) end
  V.poly("path", { pt(2, 0, 1), pt(2, FLOOR, 1) })
  V.poly("path", { pt(#OUT - 1, 0, 1), pt(#OUT - 1, FLOOR, 1) })
  lg.setLineWidth(1)
end

function H.deck()
  lg.setColor(0.62, 0.43, 0.24)
  V.poly("fill", ring(0))
  lg.setColor(0.42, 0.27, 0.15)
  for z = -100, 100, 25 do
    local a = math.abs(z)
    V.poly("path", { { a > 75 and 235 or 155, 0, z }, { a > 100 and 960 or (a > 60 and 1070 or 1130), 0, z } })
  end
  local x, z = D.world.ladderX, V.ladderZ
  lg.setColor(0.1, 0.06, 0.04)
  V.poly("fill", { { x - 24, 0, z - 24 }, { x + 24, 0, z - 24 }, { x + 24, 0, z + 24 }, { x - 24, 0, z + 24 } })
  lg.setColor(DARK)
  lg.setLineWidth(5)
  local r = ring(0)
  r[#r + 1] = r[1]
  V.poly("path", r)
  lg.setLineWidth(1)
end

function H.rail(side)
  lg.setColor(DARK)
  lg.setLineWidth(side > 0 and 2.5 or 2)
  for i = 1, #OUT - 1 do
    local a, b = pt(i, 0, side), pt(i + 1, 0, side)
    V.poly("path", { { a[1], 26, a[3] }, { b[1], 26, b[3] } })
    for k = 0, 2 do
      local x, z = a[1] + (b[1] - a[1]) * k / 3, a[3] + (b[3] - a[3]) * k / 3
      V.poly("path", { { x, 0, z }, { x, 26, z } })
    end
  end
  lg.setLineWidth(1)
end

-- 手前の水が沿う線 {x, z}
function H.waterline()
  local r = {}
  for i = 1, #OUT do
    local p = pt(i, V.waterH, 1)
    r[#r + 1] = { p[1], p[3] }
  end
  return r
end

return H
