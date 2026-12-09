-- 目的「客を故郷へ運ぶ」: 客は嵐でおびえる → 歌(拍に合った一押し)が届くと落ち着く → 一緒に歌う → 岸の人に手を振る
-- そばに立ってスペースで歌うのがいちばん効く(そのぶん持ち場は離れる)。調整は defs の D.passenger
local D = require("defs")
local music = require("music")
local ship = require("ship")
local crew = require("crew")
local ring = require("ring")
local P = {}
local lg, sin, cos, pi = love.graphics, math.sin, math.cos, math.pi
local X, W = D.passenger, D.world
local SONG = "stomp"
local COAT, SKIN, HAT = { 0.68, 0.28, 0.52 }, { 0.92, 0.72, 0.56 }, { 0.95, 0.82, 0.45 }

-- mode: "wait" 港で出港待ち / "sea" 航海中 / "land" 故郷に着いた
local st

local function drop()
  if st and st.joined then music.setSaved(0) end
  st = nil
end

local function new(mode)
  drop()
  st = { mode = mode, t = 0, fear = 0, sung = 0, scared = 0, joined = false, shaking = false,
    flash = 0, notes = {}, x = X.x }
end

function P.reset() st = nil end

function P.near(me)
  return st ~= nil and st.mode == "sea" and me.climb == 1 and math.abs(me.x - X.x) <= X.half
end

-- CPU が向かう先。おびえたら駆けつけて、落ち着くまで歌う
function P.cpuGoal()
  if st and st.mode == "sea" and st.shaking then return { x = X.x - 36, floor = 1, half = 20 } end -- 客に重ならない左隣
end

-- 歌の音符を、歌った人から客へ飛ばす。calm は届いたときに下がる怖さ
local function send(me, calm, count)
  for i = 1, count do
    st.notes[#st.notes + 1] = { x = me.x, y = crew.floorY(me.climb) - 52, t = -(i - 1) * 0.08,
      calm = calm / count, arc = 40 + i * 22 }
  end
end

-- 持ち場での一押し。遠いほど届きにくい
function P.hear(me, grade, power)
  if not st or st.mode ~= "sea" or grade == "off" then return end
  local far = math.abs(me.x - X.x) + (me.climb - 1) * X.holdFar
  local reach = math.max(X.minReach, 1 - far / X.reach)
  send(me, X.work * power * reach, grade == "perfect" and 2 or 1)
end

-- そばで歌う。t は music.clock の値
function P.sing(me, t)
  if not t or not P.near(me) then return end
  local grade, power, d = music.judge(SONG, t)
  if grade ~= "off" then send(me, X.close * power, grade == "perfect" and 4 or 2) end
  return grade, power, d
end

local function weather(s, dt)
  local c = s.cur
  local rise = c.rain * X.rain + math.max(0, c.roll - 0.02) * X.roll + math.max(0, s.flood - X.floodAt) * X.flood
  if s.flash > st.flash + 0.5 then -- 稲光が走った瞬間
    rise = rise + X.bolt / dt
  end
  st.flash = s.flash
  if c.rain < 0.2 then rise = rise - X.ease end
  return rise
end

local function sail(s, dt)
  local n = crew.counts()
  local around = (n.stomp or 0) + (n.halyard or 0) -- 近くで歌っている仲間
  st.fear = st.fear + (weather(s, dt) - around * X.crew) * dt
  for i = #st.notes, 1, -1 do
    local o = st.notes[i]
    o.t = o.t + dt / X.flight
    if o.t >= 1 then
      st.fear = st.fear - o.calm
      if st.fear > 0.05 or s.cur.rain > 0.5 then st.sung = st.sung + o.calm end
      table.remove(st.notes, i)
    end
  end
  st.fear = math.max(0, math.min(1, st.fear))
  if st.fear >= X.scared then
    st.shaking, st.scared = true, st.scared + dt
  elseif st.fear < X.calm then
    st.shaking = false
  end
  local joined = st.joined
  if not joined and st.sung >= X.join and st.fear < X.calm then joined = true
  elseif joined and st.fear >= X.scared then joined = false end
  if joined ~= st.joined then
    st.joined = joined
    music.setSaved(joined and 1 or 0)
    if joined then
      music.shout()
      st.joinedT = 0
    end
  end
  if st.joinedT then st.joinedT = st.joinedT + dt end
  s.trip.scared, s.trip.sang = st.scared, st.joined
end

function P.update(s, dt)
  if s.stage > 1 then
    if ship.route(s).goal == "home" and not s.trip.home then
      new("sea")
      s.trip.home, s.trip.scared, s.trip.sang = true, 0, false
    end
    if not s.trip.home then drop() return end
    st.t = st.t + dt
    sail(s, dt)
    return
  end
  if st and st.mode == "sea" then -- 着いた
    st.mode, st.t, st.notes = "land", 0, {}
  elseif not s.arrived then -- 起動直後の港
    if ship.route(s).goal ~= "home" then drop()
    elseif not st then new("wait") end
  end
  if not st then return end
  st.t = st.t + dt
  if st.mode == "land" then st.x = math.min(X.bow, st.x + dt * X.walk) end
end

-- ===== 絵 =====
local function note(x, y, a, size)
  lg.setColor(1, 0.9, 0.55, a)
  lg.setLineWidth(1.8)
  lg.ellipse("fill", x, y, 3.8 * size, 2.8 * size)
  lg.line(x + 3 * size, y, x + 3 * size, y - 13 * size, x + 9 * size, y - 8 * size)
end

local function trunk(x, y)
  lg.setColor(0.42, 0.24, 0.12)
  lg.rectangle("fill", x - 14, y - 17, 28, 17, 3, 3)
  lg.setColor(0.85, 0.66, 0.3)
  lg.setLineWidth(2)
  lg.line(x - 6, y - 17, x - 6, y)
  lg.line(x + 6, y - 17, x + 6, y)
  lg.arc("line", "open", x, y - 17, 5, pi, pi * 2)
end

-- (x,y) = 腰。(sx,sy) = 肩。a1, a2 = 腕の先
local function body(x, y, sx, sy, a1x, a1y, a2x, a2y)
  lg.setColor(COAT)
  lg.setLineWidth(11)
  lg.line(x, y, sx, sy)
  lg.polygon("fill", x - 9, y + 6, x + 9, y + 6, sx, sy + 4)
  lg.setLineWidth(3.5)
  lg.line(sx, sy + 3, a1x, a1y)
  lg.line(sx, sy + 3, a2x, a2y)
  lg.setColor(SKIN)
  lg.circle("fill", a1x, a1y, 2.8)
  lg.circle("fill", a2x, a2y, 2.8)
  lg.circle("fill", sx, sy - 9, 7)
  lg.setColor(HAT)
  lg.ellipse("fill", sx, sy - 14, 13, 3.5)
  lg.arc("fill", sx, sy - 14, 7, pi, pi * 2)
end

local function legs(x, hip, y, spread)
  lg.setColor(0.2, 0.14, 0.2)
  lg.setLineWidth(4.5)
  lg.line(x, hip, x - spread, y)
  lg.line(x, hip, x + spread, y)
end

-- 立ち姿。up = 振っている腕の数
local function standing(x, y, face, up, t)
  local hip, sy = y - 18, y - 38
  legs(x, hip, y, 5)
  local wave = sin(t * 9) * 0.5
  local hx, hy = x + face * (11 + wave * 12), sy - 17
  local ox, oy = x - face * 8, sy + 17
  if up == 2 then ox, oy = x - face * (11 - wave * 12), sy - 17 end
  if up == 0 then hx, hy = x + face * 8, sy + 17 end
  body(x, hip, x, sy, hx, hy, ox, oy)
end

local function atSea(s, x, y)
  local b, p = music.beatPhase(SONG)
  local sway = sin(pi * (b % 2 + p))
  if st.joined then -- 立って、一緒に歌う
    standing(x, y - math.max(0, 1 - p * 3) * 4, 1, 1, s.t * 0.7)
    for i = 0, 1 do
      local u = (s.t * 0.9 + i * 0.5) % 1
      note(x - 16 + i * 30 + sin(u * 6) * 4, y - 66 - u * 28, 1 - u, 1)
    end
  elseif st.fear >= X.scared then -- 頭を抱えてうずくまる
    trunk(x - 26, y)
    local j = sin(s.t * 38) * 1.8
    legs(x + j, y - 8, y, 9)
    body(x + j, y - 8, x + j + 7, y - 22, x + j + 1, y - 34, x + j + 14, y - 33)
    lg.setColor(0.6, 0.85, 1, 0.9)
    for i = 0, 2 do
      local u = (s.t * 1.6 + i / 3) % 1
      lg.circle("fill", x - 8 + i * 15, y - 50 - sin(u * pi) * 12 + u * 14, 2.2 * (1 - u * 0.5))
    end
  else -- トランクに腰かける。こわばると前かがみ、落ち着くと拍で揺れる
    trunk(x, y)
    local hunch = math.max(0, st.fear - X.calm) / (X.scared - X.calm)
    local calm = st.fear < X.calm and 1 or 0
    local hip = y - 19
    lg.setColor(0.2, 0.14, 0.2)
    lg.setLineWidth(4.5)
    lg.line(x, hip, x + 11, hip + 3, x + 12, y - math.max(0, sin(pi * p)) * 4 * calm)
    local sx, sy = x + sway * 4 * calm + hunch * 6, hip - 19 + hunch * 6
    body(x, hip, sx, sy, x + 10, hip - 5 - hunch * 9, x + 6, hip - 3 - hunch * 11)
  end
end

local function gauge(x, y, text)
  local f = st.fear
  local word = st.joined and "いっしょに歌う" or f >= X.scared and "おびえている"
    or f >= X.calm and "こわばっている" or "落ち着いている"
  local c = f >= X.scared and { 1, 0.45, 0.4 } or f >= X.calm and { 1, 0.8, 0.45 } or { 0.65, 0.95, 0.7 }
  lg.setColor(0.04, 0.05, 0.09, 0.7)
  lg.rectangle("fill", x - 50, y - 113, 100, 24, 5, 5)
  text(word, x - 60, y - 112, 12, c, "center", 120)
  lg.setColor(1, 1, 1, 0.2)
  lg.rectangle("fill", x - 40, y - 96, 80, 4, 2, 2)
  lg.setColor(c)
  if f > 0.01 then lg.rectangle("fill", x - 40, y - 96, 80 * f, 4, 2, 2) end
end

-- 甲板の上(船の座標で描く)
function P.draw(s, text)
  if not st then return end
  lg.push("all")
  local y = W.deckY
  if st.mode == "wait" then
    trunk(X.x - 26, y)
    standing(X.x, y, 1, 0, s.t)
    text("故郷へ帰る客", X.x - 60, y - 76, 12, { 1, 0.9, 0.75 }, "center", 120)
  elseif st.mode == "sea" then
    atSea(s, X.x, y)
    gauge(X.x, y, text)
    for _, o in ipairs(st.notes) do
      if o.t > 0 then
        local u = o.t
        note(o.x + (X.x - o.x) * u, o.y + (y - 40 - o.y) * u - sin(pi * u) * o.arc, 1, 1.2)
      end
    end
  elseif st.t < X.ashore then -- 舳先で手を振る
    local walking = st.x < X.bow
    local up = walking and 0 or st.scared > X.shaken and not st.joined and 1 or 2
    standing(st.x, y - (walking and math.abs(sin(s.t * 9)) * 4 or 0), 1, up, s.t)
    if not walking then
      local word = st.joined and "ただいまー!" or st.scared > X.shaken and "…ただいま" or "ただいま!"
      text(word, st.x - 90, y - 92, 16, { 1, 0.9, 0.75 }, "center", 180)
    end
  end
  lg.pop()
end

-- 故郷の桟橋と、待っていた人(画面の座標で描く)
function P.shore(s, text)
  if not st or st.mode ~= "land" then return end
  lg.push("all")
  local a = math.min(1, st.t)
  local x, y = 1236, 478 + (1 - a) * 140
  lg.setColor(0.24, 0.15, 0.1)
  for i = 0, 2 do lg.rectangle("fill", 1198 + i * 34, y, 8, 90) end
  lg.setColor(0.46, 0.3, 0.18)
  lg.rectangle("fill", 1188, y - 4, 92, 11)
  local function person(px, shirt, up)
    local hip, sy = y - 24, y - 50
    legs(px, hip, y - 4, 6)
    lg.setColor(shirt)
    lg.setLineWidth(12)
    lg.line(px, hip, px, sy)
    lg.setLineWidth(4)
    local w = up and sin(s.t * 8 + px) * 12 or 0
    lg.line(px, sy + 3, px - 14 + w, up and sy - 20 or sy + 20)
    lg.line(px, sy + 3, px + 8, sy + 18)
    lg.setColor(SKIN)
    lg.circle("fill", px, sy - 10, 8)
  end
  person(x, { 0.35, 0.6, 0.55 }, true)
  lg.setColor(1, 0.8, 0.4, 0.25)
  lg.circle("fill", x + 8, y - 28, 20 + sin(s.t * 3) * 3)
  lg.setColor(1, 0.86, 0.5)
  lg.circle("fill", x + 8, y - 28, 6)
  if st.t >= X.ashore then person(x - 30, COAT, true) end
  if st.t > 1.5 then text("おかえりー!", 1140, y - 96, 16, { 1, 0.9, 0.75 }, "center", 140) end
  lg.pop()
end

-- 知らせと、そばに立ったときの操作パネル(いちばん手前)
function P.hud(s, me, text)
  if not st or st.mode ~= "sea" then return end
  lg.push("all")
  if st.joinedT and st.joinedT < 3 then
    text("客が歌い出した!", 340, 190, 28, { 1, 0.9, 0.55, math.min(1, 3 - st.joinedT) }, "center", 600)
  elseif st.fear >= X.scared and not P.near(me) then
    text("客がおびえている! そばで歌おう", 340, 190, 28, { 1, 0.6, 0.5 }, "center", 600)
  end
  if P.near(me) and not me.station then
    local Q = D.panel
    lg.setColor(0.04, 0.05, 0.09, 1)
    lg.rectangle("fill", Q.x, Q.y, Q.w, Q.h, 14, 14)
    local streak = music.streak(SONG)
    text("客のそばで歌う" .. (streak > 1 and ("   ピタリ " .. streak .. " 連続") or ""),
      Q.textX, Q.y + 8, 16, { 1, 0.86, 0.3 }, "left", 420)
    text("スペースかクリックで 拍を刻む", Q.textX, Q.y + 29, 28, { 1, 1, 1 }, "left", 420)
    text("毎拍 ・ 持ち場で働く歌も、少しは届く", Q.textX, Q.y + 67, 12, { 0.7, 0.74, 0.82 }, "left", 420)
    ring.draw(SONG)
  end
  lg.pop()
end

return P
