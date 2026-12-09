-- 進行と入力(横版 ../game.lua と同じ規則)＋描く順番
local D = require("defs")
local V = require("view")
local music = require("music")
local ship = require("ship")
local crew = require("crew")
local work = require("work")
local fx = require("fx")
local ui = require("draw_ui")
local old = require("draw_world") -- 雨だけ借りる
local sea = require("sea")
local hull = require("hull")
local rig = require("rig")
local play = {}
local W = D.world
local lg = love.graphics
local s, me, spin, stroke, turning

function play.load(silent)
  ui.load()
  music.init(silent)
  s = ship.new()
  crew.init()
  me = { x = 520, floor = 1, climb = 1, face = 1, walking = false, station = nil, act = 0, z = V.walkZ }
  spin, stroke, turning = 0, 0, false
  fx.reset()
end

local function stationAt()
  if me.climb ~= me.floor then return nil end
  for _, id in ipairs(D.order) do
    local st = D.stations[id]
    if st.floor == me.floor and math.abs(me.x - st.x) <= st.half then return id end
  end
end

local function nearest()
  local best, bd
  for _, id in ipairs(D.order) do
    local st = D.stations[id]
    local d = math.abs(me.x - st.x) + math.abs(me.climb - st.floor) * 220
    if not bd or d < bd then best, bd = id, d end
  end
  return best
end

local function walk(dt)
  local down = love.keyboard.isDown
  if me.climb ~= me.floor then
    local target = me.climbTo
    local dir = target > me.climb and 1 or -1
    me.climb = me.climb + dir * dt * 2
    if (target - me.climb) * dir <= 0 then me.climb, me.floor = target, target end
    me.walking = true
    return
  end
  local dx = ((down("d") or down("right")) and 1 or 0) - ((down("a") or down("left")) and 1 or 0)
  me.walking = dx ~= 0
  if dx ~= 0 then
    me.face = dx
    me.x = math.max(W.minX, math.min(W.maxX, me.x + dx * W.walkSpeed * dt))
  end
  if math.abs(me.x - W.ladderX) <= W.ladderHalf then
    local to
    if me.floor == 1 and (down("s") or down("down")) then to = 2 end
    if me.floor == 2 and (down("w") or down("up")) then to = 1 end
    if to then
      me.x, me.climbTo = W.ladderX, to
      me.climb = me.floor + (to - me.floor) * 0.01
    end
  end
end

-- 梯子の近くでは、昇降口の奥行きに寄る
local function nearLadder(x, z)
  local k = math.max(0, 1 - math.abs(x - W.ladderX) / 90)
  return z + (V.ladderZ - z) * k
end

function play.step(dt)
  ship.update(s, dt)
  crew.update(s, dt)
  music.update(dt, nearest(), crew.counts())
  ui.update(dt)
  fx.update(dt)
  me.act = math.max(0, me.act - dt * 3)
  local z = me.station and V.stationZ[me.station] or V.walkZ
  me.z = me.z + (z - me.z) * math.min(1, dt * 6)
  local n = crew.counts()
  if n.capstan and s.anchor > 0 then spin = spin + dt * n.capstan * 0.3 end
  if n.pump then
    local b, p = music.beatPhase("pump")
    stroke = math.cos(math.pi * (b % 2 + p))
  else
    stroke = stroke * 0.95
  end
end

local function myZ() return nearLadder(me.x, me.z) end
local function myH() return (me.climb - 1) * hull.floorH end

-- 親の fx は横版の道具の位置から破片を出すので、呼ぶ間だけ斜めの画面座標に差し替える
local function hit(id, grade, x, y)
  local cap, hal, pump, deckY = D.stations.capstan.x, D.stations.halyard.x, D.stations.pump.x, W.deckY
  if id == "capstan" then
    local cx, cy = V.p(cap, 36, V.stationZ.capstan)
    D.stations.capstan.x, W.deckY = cx, cy + 36
  elseif id == "pump" then
    local cx, cy = V.p(pump, hull.floorH + 96, V.stationZ.pump - 22)
    D.stations.pump.x, W.deckY = cx, cy - 40
  elseif id == "halyard" then
    D.stations.halyard.x = x - 4
  end
  fx.hit(id, grade, x, y)
  D.stations.capstan.x, D.stations.halyard.x, D.stations.pump.x, W.deckY = cap, hal, pump, deckY
end

local function push(id, t)
  if not t then return end
  local grade, power, d = music.judge(id, t)
  ship.push(s, id, power)
  me.act = 1
  if id == "capstan" and s.anchor > 0 then spin = spin + D.work.capstanStep end
  local x, y = V.p(me.x, myH(), myZ())
  ui.pop(grade, d, x, y)
  hit(id, grade, x, y)
end

function play.update(dt)
  dt = math.min(dt, 0.05)
  walk(dt)
  local id = stationAt()
  if id ~= me.station then
    me.station = id
    work.enter()
  end
  play.step(dt)
end

function play.mousepressed(x, y, button)
  if button == 1 and me.station then work.press(me.station, x, y)
  elseif button == 2 then turning = true end
end

function play.mousereleased(_, _, button)
  if button == 1 then work.release()
  elseif button == 2 then turning = false end
end

function play.mousemoved(x, y, dx, dy)
  if turning then V.turn(dx, dy) end
  local id = me.station
  if not id then return end
  local cx, cy = V.p(D.stations.capstan.x, 36, V.stationZ.capstan)
  push(id, work.move(id, x, y, cx, cy))
end

function play.keypressed(key, isRepeat)
  if key == "escape" then love.event.quit() return end
  if key == "r" then V.reset() end
  local id = me.station
  if id and not isRepeat then push(id, work.key(id, key)) end
end

-- 横版の船員の描画を呼び出し単位で受け取り、奥行きを付ける
local function crewList()
  local draw, list = crew.sailor, {}
  crew.sailor = function(x, y, face, shirt, pose, p, beat)
    local i = #list + 1
    local climb = 1 + (y - W.deckY) / (W.holdY - W.deckY)
    local up, low = ((i * 47) % 7 - 3) * 24, 25 + ((i * 29) % 5) * 15
    local z = nearLadder(x, up + (low - up) * (climb - 1))
    list[i] = { x = x, h = (climb - 1) * hull.floorH, z = z, args = { face, shirt, pose, p, beat, false } }
  end
  crew.draw()
  crew.sailor = draw
  return list
end

local function person(c)
  local sx, sy = V.p(c.x, c.h, c.z)
  lg.setColor(0, 0, 0, 0.28)
  lg.ellipse("fill", sx, sy, 13, 13 * V.flat())
  lg.push()
  lg.translate(sx, sy)
  lg.scale(V.k * 1.05)
  lg.translate(-c.x, 0) -- 歩きの揺れが x を使うので、x は渡したまま打ち消す
  crew.sailor(c.x, 0, unpack(c.args, 1, 6))
  lg.pop()
end

local function sorted(items)
  table.sort(items, function(a, b) return a[1] < b[1] end)
  for _, it in ipairs(items) do it[2]() end
end

local function myself()
  local pose, p, beat = nil, 0, 0
  if me.walking then pose = "walk"
  elseif me.station then
    pose = me.station
    beat = music.beatPhase(me.station)
    p = me.act > 0 and 1 - me.act or 0.5
    me.face = D.stations[me.station].x >= me.x and 1 or -1
  end
  return { x = me.x, h = myH(), z = myZ(), args = { me.face, { 0.95, 0.95, 0.92 }, pose, p % 1, beat, true } }
end

local function drawShip()
  local people = crewList()
  local mine = myself()
  people[#people + 1] = mine
  local fl = hull.floorH
  local below = { { V.depth(640, 0), function() rig.mastBelow(fl) end },
    { V.depth(W.ladderX, V.ladderZ - 14), function() rig.ladder(fl, fl, 0) end },
    { V.depth(D.stations.pump.x, V.stationZ.pump - 22), function() rig.pump(fl, stroke) end } }
  local above = { { V.depth(640, 0), function() rig.mast(s) end },
    { V.depth(D.stations.capstan.x, 0), function() rig.capstan(spin) end },
    { V.depth(W.ladderX, V.ladderZ - 14), function() rig.ladder(fl, 0, 16) end } }
  for _, b in ipairs({ { 290, 20 }, { 340, 55 }, { 405, 5 }, { 1010, 25 } }) do
    below[#below + 1] = { V.depth(b[1], b[2]), function() rig.barrel(b[1], fl, b[2]) end }
  end
  for _, c in ipairs(people) do
    local t = c.h < fl / 2 and below or above
    t[#t + 1] = { V.depth(c.x, c.z), function() person(c) end }
  end
  hull.inside()
  hull.water(s)
  sorted(below)
  hull.waterFace(s)
  hull.nearSide()
  hull.deck()
  hull.rail(-1)
  sorted(above)
  hull.rail(1)
  rig.anchor(s)
  ui.youTag(V.p(mine.x, mine.h, mine.z))
end

local function labels()
  for _, id in ipairs(D.order) do
    local st = D.stations[id]
    local x, y = V.p(st.x, (st.floor - 1) * hull.floorH + 94, V.stationZ[id])
    local name = st.name
    local font = lg.getFont()
    local w = font:getWidth(name)
    lg.setColor(0.04, 0.05, 0.09, 0.55)
    lg.rectangle("fill", x - w / 2 - 6, y - 2, w + 12, font:getHeight() + 4, 5, 5)
    lg.setColor(id == me.station and { 1, 0.86, 0.3 } or { 0.95, 0.9, 0.8 })
    lg.print(name, math.floor(x - w / 2), math.floor(y))
  end
end

function play.draw()
  fx.pushSink()
  sea.back(s)
  lg.push()
  local px, py = V.p(660, -100, 0)
  lg.translate(px, py + math.sin(s.t * 1.3) * s.cur.roll * 90)
  lg.rotate(s.roll)
  lg.translate(-px, -py)
  drawShip()
  fx.draw()
  lg.pop()
  sea.front(s, hull.waterline())
  rig.wind(s)
  old.rain(s)
  lg.pop()
  fx.flash()
  -- 計器は横版のものを使う。持ち場の名札だけは位置が違うので止めて、自分で描く
  local order = D.order
  D.order = {}
  ui.draw(s, me.station)
  D.order = order
  labels()
  lg.setColor(1, 1, 1, 0.7)
  lg.printf("右ドラッグで向き ・ R で戻す", 770, 12, 500, "right")
end

return play
