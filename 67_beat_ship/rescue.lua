-- 目的「漂流者を助ける」: 人影 → ボートを下ろす → 漕いで行く → 乗せる → 漕いで帰る → 船の仲間になる
-- 漕ぐ歌と拍は帆の綱のもの(遅くて重い2拍)を使う
local D = require("defs")
local music = require("music")
local ship = require("ship")
local crew = require("crew")
local world = require("draw_world")
local ring = require("ring")
local R = {}
local lg, sin, cos, pi = love.graphics, math.sin, math.cos, math.pi
local X = D.rescue
local SONG = "halyard"
local WORD = { perfect = "ピタリ!", good = "よい", off = "ずれ" }
local COLOR = { perfect = { 1, 0.86, 0.3 }, good = { 0.8, 0.95, 1 }, off = { 0.65, 0.65, 0.7 } }
local ROWING = { out = true, pickup = true, back = true }

local st -- { phase, t, row, act, down, startX, drag, armed, pop, lastBeat }

local function go(phase)
  st.phase, st.t, st.row, st.down, st.drag = phase, 0, 0, false, 0
end

function R.reset() st = nil; music.setSaved(0) end

-- ボートの画面にいる間は、歩けず、入力は櫂になる
function R.rowing() return st ~= nil and ROWING[st.phase] == true end

local function gain(power)
  if st.phase == "out" or st.phase == "back" then st.row = st.row + power end
end

-- 自分のひと漕ぎ。t は music.clock の値
function R.stroke(t)
  if not t or not R.rowing() then return end
  local grade, power, d = music.judge(SONG, t)
  gain(power)
  st.act = 1
  st.pop = { grade = grade, d = d, t = 0 }
  return grade
end

function R.press(x) st.down, st.armed, st.startX = true, true, x end
function R.release() st.down, st.drag = false, 0 end

-- 押したまま左へ引くとひと漕ぎ。右へ戻せばもう一度引ける
function R.move(x)
  if not st.down then return end
  if x > st.startX then st.startX, st.armed = x, true end
  local pulled = st.startX - x
  st.drag = st.armed and math.min(1, pulled / X.pull) or 1
  if st.armed and pulled >= X.pull then
    st.armed = false
    R.stroke(music.clock(SONG))
  elseif not st.armed and pulled < X.pull * 0.4 then
    st.armed = true
  end
end

local function start(s)
  s.trip.rescue = true
  s.heave = true
  st = { act = 0, wait = 0 }
  go("spot")
  music.shout()
end

local function finish(s)
  s.heave = false
  st = nil
end

function R.update(s, dt)
  -- 前の航海で助けた人は、次の出港までに岸へ降りる
  if s.stage > 1 and not s.trip.rescue and crew.saved() > 0 then
    crew.leave()
    s.saved = 0
    music.setSaved(0)
  end
  if not st then
    if s.stage > 1 and ship.route(s).goal == "rescue" and not s.trip.rescue
      and ship.progress(s) >= X.at then start(s) end
    return
  end
  st.t = st.t + dt
  st.act = math.max(0, st.act - dt * 2.2)
  if st.pop then
    st.pop.t = st.pop.t + dt
    if st.pop.t > 0.8 then st.pop = nil end
  end
  local p = st.phase
  if p == "spot" and st.t >= X.lower then go("out")
  elseif p == "out" or p == "back" then
    -- 仲間の漕ぎ手は2拍ごとに力を足し、波は少しずつ押し戻す
    local b = music.beatPhase(SONG)
    local i = math.floor(b / D.stations[SONG].period)
    if st.lastBeat ~= i then
      st.lastBeat = i
      gain(X.rowers * D.crewPower)
    end
    st.row = math.max(0, st.row - X.drift * dt)
    if p == "out" and st.row >= X.out then
      go("pickup")
      music.shout()
    elseif p == "back" and st.row >= X.back then
      go("board")
      s.saved = X.saved
      crew.join(X.saved)
      music.setSaved(X.saved)
      music.shout()
    end
  elseif p == "pickup" and st.t >= X.pickup then go("back")
  elseif p == "board" and st.t >= X.board then finish(s)
  end
end

-- ===== 絵 =====
local SHIRTS = { { 0.35, 0.50, 0.70 }, { 0.86, 0.84, 0.76 }, { 0.45, 0.60, 0.45 } }
local BLANKET = { 0.95, 0.55, 0.22 }
local SKIN = { 0.92, 0.72, 0.56 }

local function beatK()
  local per = D.stations[SONG].period
  local b, p = music.beatPhase(SONG)
  return (b % per + p) / per
end

-- 座った1人。lean > 0 で背中側へ反る
local function sitter(x, y, face, shirt, lean, player)
  local sx, sy = x - face * lean, y - 22
  lg.setColor(shirt)
  lg.setLineWidth(10)
  lg.line(x, y, sx, sy)
  lg.setColor(SKIN)
  lg.circle("fill", sx, sy - 9, 6.5)
  if player then
    lg.setColor(0.93, 0.16, 0.12)
    lg.arc("fill", sx, sy - 12, 8.5, pi, pi * 2)
    lg.rectangle("fill", sx - 10, sy - 13, 20, 3)
  else
    lg.setColor(0.22, 0.18, 0.2)
    lg.arc("fill", sx, sy - 12, 7, pi, pi * 2)
  end
  return sx, sy
end

local function note(x, y, a)
  lg.setColor(1, 0.9, 0.55, a)
  lg.setLineWidth(1.5)
  lg.ellipse("fill", x, y, 3.5, 2.6)
  lg.line(x + 3, y, x + 3, y - 12, x + 8, y - 8)
end

-- (x,y) = 水面の中央。face = 進む向き(1 右 / -1 左)
local function boat(s, x, y, face, aboard, scale)
  local k = beatK()
  lg.push("all")
  lg.translate(x, y + sin(s.t * 2.1) * 4)
  lg.rotate(sin(s.t * 1.4) * (0.02 + s.cur.roll * 0.6))
  lg.scale(scale)
  local back = -face -- 漕ぎ手は進む向きに背を向ける
  for i = 1, X.rowers + 1 do
    local px = (i - (X.rowers + 2) / 2) * 30 - (aboard > 0 and face * 12 or 0)
    local me = i == X.rowers + 1
    local phase = me and (1 - st.act) or k
    local lean = cos(2 * pi * phase) * 8
    local sx, sy = sitter(px, -14, back, me and { 0.95, 0.95, 0.92 } or SHIRTS[i % #SHIRTS + 1], lean, me)
    local hx, hy = px + back * (15 - lean), -24
    lg.setColor(0.17, 0.13, 0.14)
    lg.setLineWidth(3)
    lg.line(sx, sy + 4, hx, hy)
    lg.setColor(0.72, 0.55, 0.32)
    local bx = px + back * (4 + lean * 2.6)
    lg.line(hx, hy, bx, 12 - math.max(0, sin(2 * pi * phase)) * 12)
  end
  for i = 1, aboard do
    local sx, sy = sitter(face * (52 + i * 14), -16, back, BLANKET, sin(s.t * 3 + i) * 2, false)
    note(sx + 8, sy - 22 - (s.t * 14 + i * 9) % 18, 0.9)
  end
  lg.setColor(0.45, 0.27, 0.15)
  lg.polygon("fill", -98, -16, 98, -16, 76, 8, -76, 8)
  lg.setColor(0.24, 0.14, 0.09)
  lg.setLineWidth(4)
  lg.line(-100, -16, 100, -16)
  -- 水をかく泡(拍の直後)
  local splash = math.max(0, 1 - k * 4)
  lg.setColor(0.92, 0.97, 1, splash)
  for i = 1, 14 do
    local u = (i * 0.618) % 1
    lg.circle("fill", -70 + u * 150 + back * 20, 8 - (1 - splash) * 14 * ((i * 0.37) % 1), 2.5)
  end
  lg.pop()
end

local function drifters(s, x, y)
  lg.push("all")
  lg.translate(x, y + sin(s.t * 1.8 + 2) * 6)
  lg.rotate(sin(s.t * 1.1) * 0.08)
  lg.scale(1.5)
  for i = 1, X.saved do
    local px = (i - (X.saved + 1) / 2) * 34
    local sx, sy = sitter(px, -6, 1, BLANKET, sin(s.t + i * 2) * 3, false)
    lg.setColor(SKIN)
    lg.setLineWidth(3.5)
    local a = -pi / 2 + sin(s.t * 7 + i * 2) * 0.6 -- 手を振る
    lg.line(sx, sy + 4, sx + cos(a) * 20, sy + 4 + sin(a) * 20)
  end
  lg.setColor(0.36, 0.23, 0.13)
  lg.polygon("fill", -48, -6, 44, -9, 50, 4, -42, 7)
  lg.pop()
end

local function farShip(s)
  lg.push()
  lg.translate(1010, 462)
  lg.scale(0.34)
  lg.translate(-640, -440)
  world.pushShip(s)
  world.hull(s)
  world.gear(s, 0, 0)
  crew.draw(false)
  lg.pop()
  lg.pop()
end

local function panel(s, text)
  local P, k = D.panel, beatK()
  lg.setColor(0.04, 0.05, 0.09, 0.82)
  lg.rectangle("fill", P.x, P.y, P.w, P.h, 14, 14)
  local streak = music.streak(SONG)
  text("ボートの櫂" .. (streak > 1 and ("   ピタリ " .. streak .. " 連続") or ""),
    P.textX, P.y + 8, 16, { 1, 0.86, 0.3 }, "left", 360)
  text("押して 左へ引く", P.textX, P.y + 29, 28, { 1, 1, 1 }, "left", 360)
  text("2拍に1回、重い足踏みで ・ スペースでもよい", P.textX, P.y + 67, 12, { 0.7, 0.74, 0.82 }, "left", 360)
  -- お手本(白)と自分の手(金)。拍で左端に着く
  local x0, x1, cy = P.inputX - 70, P.inputX + 50, P.y + P.h / 2
  lg.setLineWidth(4)
  lg.setColor(1, 1, 1, 0.25)
  lg.line(x0, cy, x1, cy)
  lg.polygon("fill", x0 - 14, cy, x0 + 2, cy - 10, x0 + 2, cy + 10)
  local demo = k < 0.55 and 1 - k / 0.55 or 1 - (1 - k) / 0.45 -- 0 = 右端(戻した手)
  lg.setColor(1, 1, 1, 0.9)
  lg.circle("fill", x1 - (x1 - x0) * math.max(0, math.min(1, demo)), cy - 12, 7)
  lg.setColor(1, 0.8, 0.25)
  lg.circle("fill", x1 - (x1 - x0) * (st.down and st.drag or 0), cy + 12, 9)
  ring.draw(SONG)
end

-- ボートの画面
function R.scene(s, text)
  lg.push("all")
  world.sky(s)
  world.sea(s, 478, 7, 90, 18, 1.25, 1)
  farShip(s)
  world.sea(s, 498, 9, 70, 28, 1.05, 1)
  world.sea(s, 548, 10, 60, 45, 0.9, 1)
  local p = st.phase
  local near, far, edge = 760, 360, 190 -- 船のそば / 漂流者のそば / 漂流者
  local u = p == "out" and st.row / X.out or (p == "back" and st.row / X.back or 0)
  u = math.min(1, u)
  local x = p == "out" and near + (far - near) * u or (p == "back" and far + (near - far) * u or far)
  local face = p == "back" and 1 or -1
  if p == "out" then drifters(s, edge, 566) end
  if p == "pickup" then
    local k = math.min(1, st.t / X.pickup)
    if k < 0.6 then drifters(s, edge + (far - edge) * k / 1.2, 566) end
  end
  local aboard = (p == "back" or (p == "pickup" and st.t > X.pickup * 0.6)) and X.saved or 0
  boat(s, x, 570, face, aboard, 1.6)
  world.sea(s, 604, 12, 110, 60, 0.8, 0.75)
  world.rain(s)
  lg.setColor(0.93, 0.16, 0.12)
  text("あなた", x + (X.rowers / 2) * 30 * 1.6 - 40 - (aboard > 0 and face * 19 or 0), 462, 12, { 1, 0.85, 0.8 }, "center", 80)

  local title = p == "out" and "漂流者のところへ" or (p == "back" and "船へ戻る" or "引き上げる")
  text(title, 440, 24, 28, nil, "center", 400)
  if p ~= "pickup" then
    lg.setColor(0, 0, 0, 0.4)
    lg.rectangle("fill", 490, 68, 300, 10, 5, 5)
    lg.setColor(1, 0.86, 0.3)
    lg.rectangle("fill", 490, 68, 300 * u, 10, 5, 5)
  end
  if st.pop then
    local c = COLOR[st.pop.grade]
    text(WORD[st.pop.grade], x - 100, 430 - st.pop.t * 40, st.pop.grade == "perfect" and 28 or 16,
      { c[1], c[2], c[3], 1 - st.pop.t / 0.8 }, "center", 200)
  end
  panel(s, text)
  -- 画面の切り替わりは暗転から
  if p == "out" and st.t < 0.7 then
    lg.setColor(0, 0, 0, 1 - st.t / 0.7)
    lg.rectangle("fill", 0, 0, 1280, 720)
  end
  lg.pop()
end

-- 船の画面の上に重ねる: 人影の知らせと、下りていくボート
function R.deck(s, text)
  if not st or R.rowing() then return end
  lg.push("all")
  if st.phase == "spot" then
    local k = math.min(1, st.t / X.lower)
    local x, y = 150, 400 + 130 * k
    lg.setColor(0.8, 0.7, 0.5)
    lg.setLineWidth(2)
    lg.line(215, 440, x + 40, y - 10)
    lg.line(215, 440, x - 40, y - 10)
    lg.setColor(0.45, 0.27, 0.15)
    lg.polygon("fill", x - 62, y - 12, x + 62, y - 12, x + 48, y + 6, x - 48, y + 6)
    drifters(s, 60, 490)
    text("人影だ! ボートを下ろせ", 340, 190, 28, { 1, 0.9, 0.55 }, "center", 600)
  else
    text(X.saved .. "人を引き上げた", 340, 190, 28, { 1, 0.9, 0.55 }, "center", 600)
  end
  lg.pop()
end

return R
