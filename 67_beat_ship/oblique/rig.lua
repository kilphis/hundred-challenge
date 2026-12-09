-- マスト・帆・道具(斜め上)
local V = require("view")
local D = require("defs")
local ship = require("ship")
local R = {}
local lg, sin, cos, pi = love.graphics, math.sin, math.cos, math.pi
local DARK, BRASS = { 0.24, 0.14, 0.09 }, { 0.75, 0.55, 0.28 }
local MX = 640

local function line(w, color, ...)
  lg.setColor(color)
  lg.setLineWidth(w)
  V.poly("path", { ... })
  lg.setLineWidth(1)
end

local function cylinder(x, h, z, r, height, side, top)
  local k, f = V.k, V.flat()
  local ax, ay = V.p(x, h, z)
  local bx, by = V.p(x, h + height, z)
  lg.setColor(side)
  lg.ellipse("fill", ax, ay, r * k, r * k * f)
  lg.rectangle("fill", bx - r * k, by, r * k * 2, ay - by)
  lg.setColor(top)
  lg.ellipse("fill", bx, by, r * k, r * k * f)
end

function R.barrel(x, floorH, z)
  cylinder(x, floorH, z, 19, 34, { 0.5, 0.31, 0.16 }, { 0.62, 0.42, 0.22 })
  line(1.5, DARK, { x - 19, floorH + 10, z }, { x + 19, floorH + 10, z })
  line(1.5, DARK, { x - 19, floorH + 24, z }, { x + 19, floorH + 24, z })
end

function R.ladder(floorH, h0, h1)
  local x, z = D.world.ladderX, V.ladderZ - 14
  local c = { 0.78, 0.6, 0.35 }
  line(3, c, { x - 13, h0, z }, { x - 13, h1, z })
  line(3, c, { x + 13, h0, z }, { x + 13, h1, z })
  for h = h0 + 8, h1 - 4, 17 do line(3, c, { x - 13, h, z }, { x + 13, h, z }) end
end

function R.mastBelow(floorH) line(14, DARK, { MX, floorH, 0 }, { MX, 0, 0 }) end

-- 帆桁の向き (sin yard, cos yard)、風と帆のふくらみは (cos yard, -sin yard)
local function sailPoint(s, u, v, half, top, belly)
  local ux, uz = sin(s.yard), cos(s.yard)
  local b = belly * sin(pi * (0.15 + v * 0.7)) * (1 - u * u * 0.6)
  local h = top + (100 - top) * v + v * v * (1 - u * u) * 20
  return { MX + u * half * ux + b * uz, h, u * half * uz - b * ux }
end

function R.mast(s)
  line(1.2, { 0.8, 0.7, 0.5, 0.7 }, { MX, 380, 0 }, { 150, 26, 0 })
  line(1.2, { 0.8, 0.7, 0.5, 0.7 }, { MX, 380, 0 }, { 1190, 26, 0 })
  line(14, DARK, { MX, 0, 0 }, { MX, 384, 0 })
  local half, top = 128, 140 + s.sail * 200
  local belly = 10 + s.cur.wind * s.sail * 48 * (1 + 0.08 * sin(s.t * 5))
  local N, M = 10, 6
  local far = cos(math.rad(V.yaw) - s.yard) -- 奥の列から塗る
  for n = 0, N - 1 do
    local i = far >= 0 and n or N - 1 - n
    local u0, u1 = i / N * 2 - 1, (i + 1) / N * 2 - 1
    local shade = 0.8 + 0.2 * sin(pi * (i + 0.5) / N)
    for j = 0, M - 1 do
      lg.setColor(0.93 * shade, 0.89 * shade, 0.78 * shade)
      V.poly("fill", { sailPoint(s, u0, j / M, half, top, belly), sailPoint(s, u1, j / M, half, top, belly),
        sailPoint(s, u1, (j + 1) / M, half, top, belly), sailPoint(s, u0, (j + 1) / M, half, top, belly) })
    end
    if i % 2 == 0 then
      local seam = {}
      for j = 0, M do seam[#seam + 1] = sailPoint(s, u0, j / M, half, top, belly) end
      line(1, { 0.6, 0.52, 0.4, 0.5 }, unpack(seam))
    end
  end
  local ux, uz = sin(s.yard), cos(s.yard)
  local l = half + 12
  line(8, DARK, { MX - l * ux, top, -l * uz }, { MX + l * ux, top, l * uz })
  local rope = { 0.82, 0.72, 0.5 }
  line(1.5, rope, sailPoint(s, -1, 1, half, top, belly), { 290, 0, -90 })
  line(1.5, rope, sailPoint(s, 1, 1, half, top, belly), { 900, 0, 100 })
  line(1.5, rope, { MX + 6, top, 4 }, { MX + 14, 4, V.stationZ.halyard - 14 })
  lg.setColor(0.85, 0.2, 0.15)
  local f = sin(s.t * 7) * 5
  V.poly("fill", { { MX + 3, 396, 0 }, { MX + 27 + s.cur.wind * 30, 386 + f, 0 }, { MX + 3, 378, 0 } })
end

-- 巻き上げ機。横棒は甲板と平行に回る
function R.capstan(spin)
  local x, z = D.stations.capstan.x, V.stationZ.capstan
  cylinder(x, 0, z, 16, 36, DARK, { 0.35, 0.22, 0.13 })
  for i = 0, 3 do
    local a = spin + i * pi / 2
    line(5, BRASS, { x, 36, z }, { x + cos(a) * 48, 36, z + sin(a) * 48 })
  end
end

function R.pump(floorH, stroke)
  local x, z = D.stations.pump.x, V.stationZ.pump - 22
  cylinder(x, floorH, z, 10, 100, { 0.35, 0.37, 0.42 }, { 0.5, 0.52, 0.58 })
  line(5, BRASS, { x - 36, floorH + 96 - stroke * 14, z }, { x + 36, floorH + 96 + stroke * 14, z })
end

function R.anchor(s)
  local hy = -10 - s.anchor * 245
  local dark = { 0.2, 0.22, 0.26 }
  line(1.5, dark, { D.stations.capstan.x + 14, 24, 0 }, { 1186, 6, 0 }, { 1228, math.max(V.waterH, hy + 24), 0 })
  if hy - 16 < V.waterH then return end
  line(5, dark, { 1228, hy + 24, 0 }, { 1228, hy - 14, 0 })
  line(5, dark, { 1216, hy + 14, 0 }, { 1240, hy + 14, 0 })
  line(5, dark, { 1208, hy + 2, 0 }, { 1214, hy - 12, 0 }, { 1228, hy - 16, 0 },
    { 1242, hy - 12, 0 }, { 1248, hy + 2, 0 })
end

-- 風向き。帆がこの矢印の向きにふくらめば合っている
function R.wind(s)
  local x, h = 1010, 250
  local dx, dz = cos(s.cur.windDir), -sin(s.cur.windDir)
  local len = 30 + s.cur.wind * 45
  local color = ship.match(s) > 0.93 and { 1, 0.86, 0.3, 0.95 } or { 1, 1, 1, 0.8 }
  line(3 + s.cur.wind * 3, color, { x - dx * len, h, -dz * len }, { x + dx * len, h, dz * len })
  lg.setColor(color)
  local bx, bz = x + dx * len, dz * len
  V.poly("fill", { { bx + dx * 20, h, bz + dz * 20 }, { bx - dz * 12, h, bz + dx * 12 }, { bx + dz * 12, h, bz - dx * 12 } })
end

return R
