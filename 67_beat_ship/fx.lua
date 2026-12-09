-- 叩いた瞬間の演出: 破片・画面の沈み・閃光(道具の反応は react.lua)。数値は defs の D.fx
local D = require("defs")
local react = require("react")
local F = {}
local lg = love.graphics
local W, X = D.world, D.fx
local bits = {}
local sink, flash = 0, 0
local tint = { 1, 0.8, 0.35 }
local TINT = { capstan = { 1, 0.75, 0.3 }, halyard = { 0.95, 0.92, 0.8 }, pump = { 0.35, 0.7, 1 }, stomp = { 1, 0.62, 0.28 }, net = { 0.7, 0.9, 1 } }

function F.reset() bits, sink, flash = {}, 0, 0; react.reset() end

local function rnd(a, b) return a + math.random() * (b - a) end

-- 破片を1つ。ang は上向きが -pi/2
local function bit(x, y, ang, speed, kind)
  bits[#bits + 1] = { x = x, y = y, vx = math.cos(ang) * speed, vy = math.sin(ang) * speed,
    kind = kind, t = 0, life = rnd(0.35, 0.7), size = rnd(2, 5), rot = rnd(0, 6.28), spin = rnd(-12, 12) }
end

-- 持ち場ごとに、どこから何が飛ぶか。(x,y) は自分の足元
local SPRAY = {
  net = function(x, y, n)
    for _ = 1, n do bit(132 + rnd(-10, 10), 400, rnd(-2.9, -0.2), rnd(60, 220), "water") end
  end,
  stomp = function(x, y, n)
    for i = 1, n do
      if i % 2 == 0 then bit(x, y - 2, rnd(-2.6, -0.55), rnd(120, 300), "chip")
      else bit(x, y - 3, math.random() < 0.5 and rnd(-0.35, 0) or rnd(3.14, 3.5), rnd(90, 260), "dust") end
    end
  end,
  capstan = function(_, _, n)
    local cx, cy = D.stations.capstan.x, W.deckY - 36
    for i = 1, n do bit(cx + rnd(-30, 30), cy, rnd(-3.0, -0.14), rnd(110, 320), i % 3 == 0 and "spark" or "chip") end
  end,
  halyard = function(x, y, n)
    local hx, hy = D.stations.halyard.x + 4, y - 56
    for _ = 1, n do bit(hx + rnd(-4, 4), hy + rnd(-30, 20), rnd(0.2, 2.9), rnd(40, 170), "rope") end
  end,
  pump = function(_, _, n)
    local cx, cy = D.stations.pump.x, W.deckY + 40
    for _ = 1, n do bit(cx + rnd(-8, 8), cy, rnd(-2.7, -0.45), rnd(120, 330), "water") end
  end,
}

local COLOR = {
  chip = { 0.80, 0.58, 0.30 }, dust = { 0.90, 0.82, 0.66 }, spark = { 1, 0.88, 0.40 },
  rope = { 0.93, 0.82, 0.55 }, water = { 0.62, 0.86, 1 },
}

function F.hit(id, grade, x, y)
  local g = X.grade[grade]
  local first = #bits + 1
  SPRAY[id](x, y, g.bits)
  if g.grey then
    for i = first, #bits do bits[i].grey = true; bits[i].vx, bits[i].vy = bits[i].vx * 0.5, bits[i].vy * 0.5 end
  end
  sink, flash = math.max(sink, g.sink), math.max(flash, g.flash)
  tint = TINT[id]
  react.hit(id, grade, x)
end

-- 画面をぐっと沈めて光らせる(集まる仕事で全員の足がそろったとき)
function F.kick(down, light)
  sink, flash = math.max(sink, down), math.max(flash, light or 0)
end

function F.update(dt)
  react.update(dt)
  for i = #bits, 1, -1 do
    local b = bits[i]
    b.t = b.t + dt
    local heavy = b.kind == "dust" and 0.15 or 1
    b.vy = b.vy + X.gravity * heavy * dt
    if b.kind == "dust" then b.vx, b.vy = b.vx * (1 - 3 * dt), b.vy * (1 - 3 * dt) end
    b.x, b.y, b.rot = b.x + b.vx * dt, b.y + b.vy * dt, b.rot + b.spin * dt
    if b.t > b.life then table.remove(bits, i) end
  end
  sink = sink * math.exp(-dt / X.sinkDecay)
  flash = flash * math.exp(-dt / X.flashDecay)
end

-- 船の変形の中で呼ぶ
function F.draw()
  for _, b in ipairs(bits) do
    local a = 1 - (b.t / b.life) ^ 2
    local c = b.grey and { 0.68, 0.68, 0.72 } or COLOR[b.kind]
    lg.setColor(c[1], c[2], c[3], a)
    if b.kind == "dust" then
      lg.setColor(c[1], c[2], c[3], a * 0.6)
      lg.circle("fill", b.x, b.y, b.size * (1 + b.t * 4))
    elseif b.kind == "water" then lg.circle("fill", b.x, b.y, b.size * 0.8)
    elseif b.kind == "chip" then
      local dx, dy = math.cos(b.rot) * b.size, math.sin(b.rot) * b.size
      lg.setLineWidth(2.5)
      lg.line(b.x - dx, b.y - dy, b.x + dx, b.y + dy)
    else -- 火花・綱くずは飛ぶ向きに尾を引く
      lg.setLineWidth(2)
      lg.line(b.x, b.y, b.x - b.vx * 0.035, b.y - b.vy * 0.035)
    end
  end
  lg.setLineWidth(1)
end

-- 世界の描画の前に呼ぶ。下へ沈めて、端の隙間が出ない分だけ拡大する(呼んだ側で pop)
function F.pushSink()
  local w, h = 1280, 720
  local zoom = 1 + sink * 2.2 / h
  lg.push()
  lg.translate(w / 2, h / 2 + sink)
  lg.scale(zoom)
  lg.translate(-w / 2, -h / 2)
end

function F.flash()
  if flash < 0.005 then return end
  lg.setBlendMode("add")
  lg.setColor(tint[1], tint[2], tint[3], flash)
  lg.rectangle("fill", 0, 0, 1280, 720)
  lg.setBlendMode("alpha")
end

return F
