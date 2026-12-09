-- 全体の組み立て(プレイヤー・入力・描く順番)
local D = require("defs")
local music = require("music")
local shout = require("shout")
local ship = require("ship")
local crew = require("crew")
local work = require("work")
local world = require("draw_world")
local ui = require("draw_ui")
local fx = require("fx")
local manga = require("manga")
local react = require("react")
local cpu = require("cpu")
local voyage = require("voyage")
local rescue = require("rescue")
local fishing = require("fishing")
local fishart = require("draw_fishing")
local passenger = require("passenger")
local salvage = require("salvage")
local gather = require("gather")
local game = {}
local W = D.world
local s, me, spin, stroke, keep, book

function game.load(silent)
  ui.load()
  manga.load()
  manga.reset()
  music.init(silent)
  s = ship.new()
  keep, book = not silent, false -- 撮影中は日誌を読み書きしない
  if keep then s.voyage = voyage.count() + 1 end
  crew.init()
  me = { x = 520, floor = 1, climb = 1, face = 1, walking = false, station = nil, act = 0 }
  spin, stroke = 0, 0
  fx.reset()
  gather.reset()
  rescue.reset()
  s.pick = D.voyage.start - s.voyage
  fishing.reset()
  fishart.reset()
  passenger.reset()
  salvage.reset()
end

local function stationAt()
  if me.climb ~= me.floor then return nil end
  for _, id in ipairs(D.order) do
    local st = D.stations[id]
    if ship.has(s, id) and st.floor == me.floor and math.abs(me.x - st.x) <= st.half then return id end
  end
end

local function nearest()
  local best, bd
  for _, id in ipairs(D.order) do
    local st = D.stations[id]
    local d = math.abs(me.x - st.x) + math.abs(me.climb - st.floor) * 220
    if ship.has(s, id) and (not bd or d < bd) then best, bd = id, d end
  end
  return best
end

-- dx: 歩く向き、up/dn: 梯子を上る/下りる(キーボードか CPU から)
local function walk(dt, dx, up, dn)
  if me.climb ~= me.floor then -- 梯子の途中
    local target = me.climbTo
    local dir = target > me.climb and 1 or -1
    me.climb = me.climb + dir * dt * 2
    if (target - me.climb) * dir <= 0 then me.climb, me.floor = target, target end
    me.walking = true
    return
  end
  me.walking = dx ~= 0
  if dx ~= 0 then
    me.face = dx
    me.x = math.max(W.minX, math.min(W.maxX, me.x + dx * W.walkSpeed * dt))
  end
  if math.abs(me.x - W.ladderX) <= W.ladderHalf then
    local to
    if me.floor == 1 and dn then to = 2 end
    if me.floor == 2 and up then to = 1 end
    if to then
      me.x, me.climbTo = W.ladderX, to
      me.climb = me.floor + (to - me.floor) * 0.01
    end
  end
end

-- 出港・灯りが見えた・着いた・歓声
local function events(dt)
  if s.event == "sight" then music.shout() end
  if s.event == "depart" then shout.depart(music.lyricsId()) end
  if s.event == "arrive" and shout.arrive() then s.nextCheer = math.huge end -- 歓声が無ければ下の「ヘイ!」
  if s.event == "arrive" and keep then voyage.save(s.card) end
  s.event = nil
  local streak = 0
  for _, id in ipairs(D.order) do streak = math.max(streak, music.streak(id)) end
  ship.surge(s, streak, dt)
  if (s.cheer or 0) > 0 then
    s.nextCheer = s.nextCheer - dt
    if s.nextCheer <= 0 then
      music.shout()
      s.nextCheer = D.voyage.cheerEvery
    end
  end
  if s.stage > 1 and cpu.on then s.trip.cpu = true end
end

function game.state() return s end

-- 時間を進める(--shot でも使う)
function game.step(dt)
  ship.update(s, dt)
  events(dt)
  rescue.update(s, dt)
  if cpu.on and s.fishing and (s.fish >= D.cpu.fishFull or s.flood >= D.cpu.fishFlood) then fishing.back(s) end
  fishing.update(s, dt)
  salvage.update(s, dt)
  fishart.update(s, dt)
  voyage.update(s, dt)
  crew.update(s, dt)
  gather.update(s, dt, me)
  passenger.update(s, dt)
  local near = passenger.near(me) and not me.station and "stomp" or nearest()
  music.update(dt, rescue.rowing() and "halyard" or near, crew.counts())
  ui.update(dt)
  manga.update(dt)
  fx.update(dt)
  me.act = math.max(0, me.act - dt * 3)
  local n = crew.counts()
  if n.capstan and (s.anchor > 0 or s.salvaging) then spin = spin + dt * n.capstan * 0.3 end
  if n.pump then
    local b, p = music.beatPhase("pump")
    stroke = math.cos(math.pi * (b % 2 + p))
  else
    stroke = stroke * 0.95
  end
end

local function headPos()
  return me.x, crew.floorY(me.climb)
end

-- 一押しのあと(日誌の記録・体の沈み・判定の文字と演出)
local function struck(id, grade, d)
  if s.stage > 1 then
    if grade == "perfect" then s.trip.hits = s.trip.hits + 1 end
    s.trip.streak = math.max(s.trip.streak, music.streak(id))
  end
  me.act = 1
  local x, y = headPos()
  ui.pop(grade, d, x, y)
  fx.hit(id, grade, x, y)
end

local function push(id, t)
  if not t then return end
  local grade, power, d = music.judge(id, t)
  ship.push(s, id, power)
  gather.struck(s, id, grade)
  if id == "capstan" and (s.anchor > 0 or s.salvaging) then spin = spin + D.work.capstanStep end
  passenger.hear(me, grade, power)
  struck(id, grade, d)
end

-- 客のそばで歌う(持ち場の仕事はしない)
local function sing(t)
  local grade, _, d = passenger.sing(me, t)
  if not grade then return end
  me.face = D.passenger.x >= me.x and 1 or -1
  struck("stomp", grade, d)
end

-- --shot --hit 用: 自分を持ち場に置いて、ピタリを1回出す
function game.demoHit(id)
  local st = D.stations[id]
  me.x, me.floor, me.climb, me.station, me.act = st.x - (id == "capstan" and 40 or 0), st.floor, st.floor, id, 1
  local x, y = headPos()
  ui.pop("perfect", 0, x, y)
  fx.hit(id, "perfect", x, y)
end

function game.update(dt)
  dt = math.min(dt, 0.05)
  if rescue.rowing() then -- ボートの上。歩かず、漕ぐ
    if me.station then
      me.station = nil
      work.enter()
      cpu.leave()
    end
    if cpu.on then rescue.stroke(cpu.hit("halyard")) end
    game.step(dt)
    return
  end
  if cpu.on then
    cpu.goal = passenger.cpuGoal()
    walk(dt, cpu.intent(me, s, dt))
  else
    local down = love.keyboard.isDown
    local dx = ((down("d") or down("right")) and 1 or 0) - ((down("a") or down("left")) and 1 or 0)
    walk(dt, dx, down("w") or down("up"), down("s") or down("down"))
  end
  local id = stationAt()
  if id ~= me.station then
    me.station = id
    work.enter()
    cpu.leave()
  end
  if cpu.on and id then push(id, cpu.hit(id))
  elseif cpu.on and cpu.goal and passenger.near(me) then sing(cpu.hit("stomp")) end
  game.step(dt)
end

function game.mousepressed(x, y, button)
  if button == 1 and s.card then s.card = nil return end -- 日誌はクリックでも閉じる
  if rescue.rowing() then
    if button == 1 and not cpu.on then rescue.press(x) end
    return
  end
  local id = me.station
  if not id and button == 1 and not cpu.on and passenger.near(me) then sing(music.clock("stomp")) return end
  if not id or cpu.on then return end
  if id == "net" then push(id, work.press(id, x, y, button)) -- 左右のどちらのボタンでも
  elseif button == 1 then push(id, work.press(id, x, y)) end -- 返るのは踏み鳴らしの時だけ
end

function game.mousereleased(_, _, button)
  if button == 1 then
    work.release()
    if rescue.rowing() then rescue.release() end
  end
end

function game.mousemoved(x, y)
  if rescue.rowing() then
    if not cpu.on then rescue.move(x) end
    return
  end
  local id = me.station
  if not id or cpu.on then return end
  push(id, work.move(id, x, y, D.stations.capstan.x, W.deckY - 36 + s.fish * D.fishing.sink))
end

function game.keypressed(key, isRepeat)
  if key == "escape" then love.event.quit() return end
  if key == "r" and not isRepeat and s.fishing then fishing.back(s) return end
  if key == "tab" and s.stage == 1 and not s.dropping then s.pick = s.pick + 1 return end
  if key == "c" and not isRepeat then
    cpu.toggle()
    work.enter()
    return
  end
  if key == "j" and not isRepeat then book = not book return end
  if (key == "return" or key == "kpenter") and s.card then s.card = nil return end
  if rescue.rowing() then
    if key == "space" and not isRepeat and not cpu.on then rescue.stroke(music.clock("halyard")) end
    return
  end
  local id = me.station
  if not id and key == "space" and not isRepeat and not cpu.on and passenger.near(me) then sing(music.clock("stomp")) end
  if id and not isRepeat and not cpu.on then push(id, work.key(id, key)) end
end

function game.draw()
  if rescue.rowing() then
    rescue.scene(s, ui.text)
    ui.cpuTag(cpu.on)
    if book then voyage.book(ui.text) end
    love.graphics.setColor(1, 1, 1)
    return
  end
  fx.pushSink()
  world.sky(s)
  voyage.land(s)
  fishart.sea(s)
  world.sea(s, 478, 7, 90, 18, 1.25, 1)
  world.sea(s, 498, 9, 70, 28, 1.05, 1)
  world.pushShip(s)
  world.hull(s)
  fishart.hold(s)
  world.gear(s, spin, stroke)
  fishart.net(s)
  salvage.deck(s)
  local answering = (s.hoist or 0) > 0 and s.hoist <= D.shout.answerDur -- 掛け声に応える間も手を上げる
  local cheering = (s.cheer or 0) > 0 or answering
  crew.draw(cheering)
  gather.draw(ui.text)
  passenger.draw(s, ui.text)
  -- 自分
  local x, y = headPos()
  local pose, p, beat = nil, 0, 0
  if me.walking then pose = "walk"
  elseif me.station then
    pose = me.station
    beat, p = music.beatPhase(me.station)
    -- 自分の体は、自分が押した瞬間に沈む
    p = me.act > 0 and 1 - me.act or 0.5
    me.face = (D.stations[me.station].x >= me.x and me.station ~= "net") and 1 or -1
  elseif me.act > 0 then -- 客のそばで拍を踏む
    pose, p = "stomp", 1 - me.act
  end
  if cheering and not me.walking then pose = "cheer" end
  crew.sailor(x, y, me.face, { 0.95, 0.95, 0.92 }, pose, p % 1, beat, true)
  ui.youTag(x, y)
  world.flood(s)
  fx.draw()
  react.draw(s, spin)
  love.graphics.pop()
  world.sea(s, 528, 10, 60, 45, 0.9, 0.24)
  voyage.wake(s)
  world.sea(s, 668, 12, 110, 60, 0.8, 0.8)
  salvage.sea(s)
  world.rain(s)
  love.graphics.pop()
  passenger.shore(s, ui.text)
  fx.flash()
  manga.draw()
  ui.draw(s, me.station, not cpu.on and me.station and work.view(me.station) or nil)
  ui.cpuTag(cpu.on)
  rescue.deck(s, ui.text)
  fishart.hud(s, ui.text)
  salvage.hud(s, ui.text)
  passenger.hud(s, me, ui.text)
  ui.voyage(s, book)
end

return game
