-- 自動の船員と、人の絵
local D = require("defs")
local react = require("react")
local music = require("music")
local ship = require("ship")
local C = {}
local W = D.world
-- 集まる仕事(gather.lua が毎フレーム書く): gap = 一人分あける持ち場、hold = 溜めて待つ持ち場
-- power = 持ち場ごとの船員の力の倍率、override(c, pose, p) = 姿勢の差し替え
C.gap, C.hold, C.power, C.override = nil, nil, {}, nil
local list, timer, lastBeat = {}, 0, {}
local SHIRTS = { {0.86,0.84,0.76}, {0.35,0.50,0.70}, {0.80,0.62,0.30}, {0.45,0.60,0.45}, {0.72,0.72,0.78} }

function C.init()
  list, timer, lastBeat = {}, 0, {}
  math.randomseed(3)
  for i = 1, D.crewCount do
    list[i] = { x = 250 + i * 62, floor = 1, climb = 1, station = nil, dx = 0,
      shirt = SHIRTS[i % #SHIRTS + 1], seed = math.random(), face = 1, walking = false }
  end
end

local function needs(s)
  local n = {
    capstan = (s.stage == 1 and not s.dropping and not s.card) and s.anchor * 2.5 or 0,
    halyard = (1 - s.sail) * 1.2,
    stomp = math.min(1.4, math.abs(s.yard - s.cur.windDir)) * 1.2,
    pump = s.flood * 2.5,
    net = 0,
  }
  if s.fishing then -- 漁場では船を止めているので、帆より網
    n.net, n.halyard, n.stomp = 1.4 - s.fish * 0.5, n.halyard * 0.2, n.stomp * 0.2
  end
  if s.salvaging then -- 沈没地点では船を止めているので、帆より巻き上げ機
    n.capstan, n.halyard, n.stomp = 1.8, n.halyard * 0.2, n.stomp * 0.2
  end
  return n
end
C.needs = needs

-- 困り具合に比例して人数を配る。今いる人はなるべく残す
local function reassign(s)
  local need, total = needs(s), 0
  for _, id in ipairs(D.order) do
    need[id] = need[id] + (ship.has(s, id) and 0.18 or 0)
    total = total + need[id]
  end
  local want, rest, left = {}, {}, #list
  for _, id in ipairs(D.order) do
    local q = need[id] / total * #list
    want[id] = math.floor(q)
    left = left - want[id]
    rest[#rest + 1] = { id = id, r = q - want[id] }
  end
  table.sort(rest, function(a, b) return a.r > b.r end)
  for i = 1, left do want[rest[i].id] = want[rest[i].id] + 1 end

  local have, free = {}, {}
  for _, c in ipairs(list) do
    local id = c.station
    if id and (have[id] or 0) < want[id] then have[id] = (have[id] or 0) + 1
    else free[#free + 1] = c end
  end
  for _, id in ipairs(D.order) do
    while (have[id] or 0) < want[id] and #free > 0 do
      table.remove(free).station = id
      have[id] = (have[id] or 0) + 1
    end
  end
  -- 持ち場の中の立ち位置。集まる持ち場では最初の1つ(k=0)をあなたのために空ける
  local n = {}
  for _, c in ipairs(list) do
    local k = n[c.station] or (c.station == C.gap and 1 or 0)
    n[c.station] = k + 1
    c.dx = C.slotDx(c.station, k)
  end
end

-- 持ち場 id の k 番目の立ち位置(持ち場の中心からの px)
function C.slotDx(id, k)
  local side = k % 2 == 0 and -1 or 1
  if id == "halyard" then return side * (18 + math.floor(k / 2) * 17) end
  return side * (30 + math.floor(k / 2) * (D.stations[id].half > 100 and 36 or 22))
end

-- 持ち場ごとの割り当て人数(歩いている途中も数える)
function C.assigned()
  local n = {}
  for _, c in ipairs(list) do
    if c.station then n[c.station] = (n[c.station] or 0) + 1 end
  end
  return n
end

function C.list() return list end

local function move(c, dt)
  local st = D.stations[c.station]
  local step = W.walkSpeed * 0.6 * (0.8 + c.seed * 0.4) * dt
  local goal = st.x + c.dx
  if c.floor ~= st.floor then
    goal = W.ladderX
    if math.abs(c.x - goal) < 2 then
      local dir = st.floor > c.floor and 1 or -1
      c.climb = c.climb + dir * dt * 1.6
      c.walking = true
      if (dir > 0 and c.climb >= st.floor) or (dir < 0 and c.climb <= st.floor) then
        c.climb, c.floor = st.floor, st.floor
      end
      return
    end
  end
  local d = goal - c.x
  if math.abs(d) <= step then
    c.x, c.walking = goal, false
    c.face = (st.x > c.x and c.station ~= "net") and 1 or -1
  else
    c.face = d > 0 and 1 or -1
    c.x, c.walking = c.x + c.face * step, true
  end
end

-- 助けた人が船の仲間に加わる(毛布の色。働いて、歌う)
function C.join(n)
  for i = 1, n do
    list[#list + 1] = { x = 230 + i * 30, floor = 1, climb = 1, station = "stomp", dx = -60 + i * 26,
      shirt = { 0.95, 0.55, 0.22 }, seed = math.random(), face = 1, walking = false, saved = true }
  end
  timer = 0
end

function C.leave()
  for i = #list, 1, -1 do
    if list[i].saved then table.remove(list, i) end
  end
  timer = 0
end

function C.saved()
  local n = 0
  for _, c in ipairs(list) do if c.saved then n = n + 1 end end
  return n
end

local function present(c)
  local st = D.stations[c.station]
  return c.floor == st.floor and math.abs(c.x - st.x - c.dx) < 3
end
C.present = present

function C.counts()
  local n = {}
  for _, c in ipairs(list) do
    if c.station and present(c) then n[c.station] = (n[c.station] or 0) + 1 end
  end
  return n
end

function C.refresh() timer = 0 end

function C.update(s, dt)
  timer = timer - dt
  if timer <= 0 then
    reassign(s)
    timer = D.crewReassign
  end
  for _, c in ipairs(list) do move(c, dt) end
  -- 拍が変わるたびに、持ち場にいる人数ぶん押す
  local n = C.counts()
  for _, id in ipairs(D.order) do
    local b = music.beatPhase(id)
    if lastBeat[id] ~= b then
      lastBeat[id] = b
      if n[id] and C.hold ~= id then ship.push(s, id, n[id] * D.crewPower * (C.power[id] or 1)) end
    end
  end
end

-- 1人を描く。(x,y)は足元。pose=持ち場 id か "walk"/nil、p=拍の中の位置
function C.sailor(x, y, face, shirt, pose, p, beat, isPlayer)
  if y == W.deckY then y = y + react.lift(x) end -- 踏み鳴らしで跳ねる
  local lg = love.graphics
  local lift, dip, lean = 0, 0, 0
  local hx, hy = 7, -20 -- 手の位置(腰から)
  if pose == "cheer" then -- 両手を上げて跳ねる
    lift = math.abs(math.sin(love.timer.getTime() * 7 + x * 0.07)) * 9
    y = y - lift
    lift, hx, hy = 0, 10, -42
  elseif pose == "beckon" then -- 振り返って、上げた手を振る
    hx, hy = 9 + math.sin(love.timer.getTime() * 11) * 5, -44
  elseif pose == "crouch" then -- 溜め: 腰を落として綱を握り込む
    dip, lean, hx, hy = 9, 9, 15, -10
  elseif pose == "stumble" then -- つんのめる(p = 0..1 でよろけが戻る)
    local k = 1 - p
    lean, dip, hx, hy = 13 * k, 7 * k, 16 + 6 * math.sin(p * 20), -30 + 14 * k
  elseif pose == "walk" then
    lift = math.abs(math.sin(love.timer.getTime() * 9 + x * 0.05)) * 6
    hx, hy = 8, -14
  elseif pose then
    lift = math.sin(math.pi * p ^ 1.6) * 11          -- ゆっくり上げて、拍で打ち下ろす
    dip = math.max(0, 1 - p * 4) * 5
    if pose == "capstan" then lean, hx, hy = 8, 17, -20
    elseif pose == "halyard" then
      local pull = (beat % 2 + p) / 2
      hx, hy = 10, pull < 0.75 and -26 - pull * 28 or -47 + (pull - 0.75) * 100
      lift = (beat % 2 == 1) and lift or lift * 0.3
    elseif pose == "pump" then lean, hx, hy = 5, 15, -24 + math.cos(math.pi * (beat % 2 + p)) * 13; lift = lift * 0.4
    elseif pose == "net" then -- 後ろに体を倒して、右手左手と手繰る
      lean = -4 - (1 - p) * 5
      hx, hy, lift = (beat % 2 == 0) and 17 - p * 12 or 5 + p * 12, -22, lift * 0.3
    else hx, hy = 12, -18 - lift end
  end
  local hipY = y - 17 + dip * 0.6
  local sx, sy = x + face * lean, hipY - 19 + dip * 0.4
  lg.setLineWidth(4.5)
  lg.setColor(0.17, 0.13, 0.14)
  lg.line(x, hipY, x - face * 6, y)
  lg.line(x, hipY, x + face * (5 + lift * 0.4), hipY + 8 - lift * 0.5, x + face * 6, y - lift)
  lg.setColor(shirt)
  lg.setLineWidth(10)
  lg.line(x, hipY, sx, sy)
  lg.setLineWidth(3.5)
  lg.line(sx, sy + 3, x + face * hx, hipY + hy)
  lg.setColor(0.92, 0.72, 0.56)
  lg.circle("fill", x + face * hx, hipY + hy, 2.6)
  if pose == "cheer" then
    lg.setColor(shirt)
    lg.line(sx, sy + 3, x - face * hx, hipY + hy)
    lg.setColor(0.92, 0.72, 0.56)
    lg.circle("fill", x - face * hx, hipY + hy, 2.6)
  end
  lg.circle("fill", sx + face * 1, sy - 8, 6.5)
  if isPlayer then
    lg.setColor(0.93, 0.16, 0.12)
    lg.arc("fill", sx + face, sy - 11, 8.5, math.pi, math.pi * 2)
    lg.rectangle("fill", sx + face - 10, sy - 12, 20, 3)
  else
    lg.setColor(0.22, 0.18, 0.2)
    lg.arc("fill", sx + face, sy - 11, 7, math.pi, math.pi * 2)
  end
  lg.setLineWidth(1)
end

function C.floorY(f) return W.deckY + (f - 1) * (W.holdY - W.deckY) end

function C.draw(cheering)
  for _, c in ipairs(list) do
    local pose, p, beat = "walk", 0, 0
    if not c.walking then
      if present(c) then
        pose = c.station
        beat, p = music.beatPhase(c.station)
        p = (p + (c.seed - 0.5) * 0.06) % 1
      else pose = nil end
    end
    if C.override and not c.walking then pose, p = C.override(c, pose, p) end
    if cheering and not c.walking then pose = "cheer" end
    C.sailor(c.x, C.floorY(c.climb), c.face, c.shirt, pose, p, beat, false)
    if c.saved then -- 歌っているしるし
      local up = (love.timer.getTime() * 14 + c.seed * 40) % 20
      local x, y = c.x + 8, C.floorY(c.climb) - 52 - up
      love.graphics.setColor(1, 0.9, 0.55, 1 - up / 20)
      love.graphics.setLineWidth(1.5)
      love.graphics.ellipse("fill", x, y, 3.5, 2.6)
      love.graphics.line(x + 3, y, x + 3, y - 12, x + 8, y - 8)
      love.graphics.setLineWidth(1)
    end
  end
end

return C
