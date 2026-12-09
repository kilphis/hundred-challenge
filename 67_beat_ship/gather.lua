-- 集まる仕事: 船員が一か所に大勢集まったとき、あなたが入らないと仕事がそろわない
-- 空いた一人分 / あと一人分の重さ / せーので待たれる / 声の穴 / 外すと全員がよろける。数値は D.gather
local D = require("defs")
local crew = require("crew")
local music = require("music")
local ship = require("ship")
local fx = require("fx")
local manga = require("manga")
local G = {}
local X = D.gather
local lg, sin = love.graphics, math.sin

local st, now

function G.reset()
  now = 0
  st = { id = nil, mode = nil, beat = nil, count = 0, wait = 0, beats = 0, here = false,
    sync = -9, stumble = -9, joined = -9, beckon = nil, me = nil }
  crew.gap, crew.hold, crew.power = nil, nil, {}
end
G.reset()

-- いちばん大勢が割り当てられた持ち場(X.min 人以上)。今の持ち場は少し減っても続ける
local function pick(s)
  local n, best = crew.assigned(), nil
  for _, id in ipairs(D.order) do
    if ship.has(s, id) and (n[id] or 0) >= X.min and (not best or n[id] > n[best]) then best = id end
  end
  local cur = st.id
  if cur and ship.has(s, cur) and (n[cur] or 0) >= X.min - X.keep
    and (not best or n[best] <= n[cur] + 1) then return cur end
  return best
end

local function slot()
  local S = D.stations[st.id]
  return S.x + crew.slotDx(st.id, 0), crew.floorY(S.floor)
end

-- 空いた場所にいちばん近い船員(振り返って手招きする人)
local function beckoner()
  local sx = slot()
  local best, bd
  for _, c in ipairs(crew.list()) do
    if c.station == st.id and not c.walking and crew.present(c) then
      local d = math.abs(c.x - sx)
      if not bd or d < bd then best, bd = c, d end
    end
  end
  return best
end

-- 船員の姿勢の差し替え(crew.draw から呼ばれる)
crew.override = function(c, pose, p)
  if not st.id or c.station ~= st.id or not crew.present(c) then return pose, p end
  if c == st.beckon then
    c.face = st.me.x < c.x and -1 or 1
    return "beckon", p
  end
  local k = now - st.stumble
  if k < X.stumbleTime then return "stumble", k / X.stumbleTime end
  if crew.hold == st.id then return "crouch", p end
  local q = now - st.sync
  if q < X.syncTime then return pose, q / X.syncTime end -- 全員が同じ瞬間に打ち下ろす
  return pose, p
end

function G.update(s, dt, me)
  now, st.me = now + dt, me
  local id = pick(s)
  if id ~= st.id then
    st.id, st.mode, st.here = id, nil, false
    crew.gap = id
    crew.refresh()
  end
  crew.power, crew.hold, st.beckon = {}, nil, nil
  local here = id ~= nil and me.station == id
  music.gather(id, id ~= nil and not here)
  if not id then return end
  local b = music.beatPhase(id)
  if here and not st.here then -- 入った瞬間: 音頭取りが「セー・ノッ」と数える
    st.mode, st.count, st.beat, st.joined = "count", 0, b, now
  end
  st.here = here
  if not here then
    crew.power[id] = X.alone -- 一人分足りない
    st.mode, st.beckon = nil, beckoner()
    return
  end
  if not me.walking then -- 空いた場所に体が収まる
    local sx = slot()
    me.x = me.x + (sx - me.x) * math.min(1, dt * X.snap)
  end
  if st.mode == "count" then
    crew.hold = id
    if b ~= st.beat then
      st.beat, st.count = b, st.count + 1
      manga.pop(X.count[st.count])
      if st.count >= #X.count then st.mode, st.wait = "hold", 0 end
    end
  elseif st.mode == "hold" then -- あなたが打つまで、全員が溜めて待つ
    crew.hold = id
    st.wait = st.wait + dt
    if st.wait > X.holdMax then st.mode, st.beats = nil, 0 end
  elseif b ~= st.beat then -- X.every 拍ごとに数え直してそろえる
    st.beat, st.beats = b, st.beats + 1
    if st.beats >= X.every then st.mode, st.count, st.beats = "count", 0, 0 end
  end
end

-- あなたの一押しのあと(game.push から)
function G.struck(s, id, grade)
  if id ~= st.id then return end
  if grade == "off" then st.stumble = now return end -- 全員がつんのめる。溜めはそのまま
  if st.mode == "hold" then -- 待っていた全員が一斉に引く
    st.mode, st.beats = nil, 0
    ship.push(s, id, (crew.counts()[id] or 0) * D.crewPower * X.burst)
    st.sync = now
    fx.kick(X.burstSink, X.burstFlash)
    manga.pop(X.word)
  elseif grade == "perfect" then -- 全員の足が同時に甲板を踏む
    st.sync = now
    fx.kick(X.stompSink, 0)
  end
end

-- 世界の中に描く(船員のあと)。text は ui.text
function G.draw(text)
  if not st.id then return end
  local S = D.stations[st.id]
  local x, y = slot()
  local pulse = 0.5 + 0.5 * sin(now * 5)
  if not st.here then -- 空いた一人分: 床の光と、人の形の線
    lg.setColor(1, 0.85, 0.4, 0.15 + 0.2 * pulse)
    lg.ellipse("fill", x, y, 18, 5)
    lg.setColor(1, 0.9, 0.55, 0.3 + 0.4 * pulse)
    lg.setLineWidth(2)
    lg.circle("line", x, y - 45, 6.5)
    lg.line(x, y - 37, x, y - 17, x - 6, y)
    lg.line(x, y - 17, x + 6, y)
    lg.line(x, y - 32, x + 9, y - 24)
    lg.setLineWidth(1)
  end
  -- あと一人分の刻み: 集まった人数ぶんの頭と、あなたの1つ
  local n = crew.counts()[st.id] or 0
  local gap, my = 13, y - 96
  local x0 = S.x - n * gap / 2
  for i = 1, n do
    lg.setColor(0.22, 0.18, 0.2, 0.9)
    lg.circle("fill", x0 + (i - 1) * gap, my, 4.5)
  end
  local hx = x0 + n * gap
  lg.setColor(0.93, 0.16, 0.12, st.here and 1 or 0.4 + 0.6 * pulse)
  lg.setLineWidth(2)
  lg.circle(st.here and "fill" or "line", hx, my, 5.5)
  lg.setLineWidth(1)
  if not st.here then
    text("あと一人!", S.x - 80, my - 26, 16, { 1, 0.55, 0.45 }, "center", 160)
  elseif st.mode == "hold" then
    text("いまだ!", S.x - 80, my - 26, 16, { 1, 0.9, 0.5 }, "center", 160)
  elseif now - st.joined < X.joinedShow then
    text("そろった", S.x - 80, my - 26, 16, { 1, 0.9, 0.5 }, "center", 160)
  end
  if st.beckon then
    text(X.call, st.beckon.x - 80, y - 76, 12, { 1, 1, 1 }, "center", 160)
  end
end

return G
