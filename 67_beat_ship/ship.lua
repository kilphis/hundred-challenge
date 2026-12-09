-- 船の状態と航海の進み
local D = require("defs")
local P = {}

local function clamp(v, a, b) return v < a and a or (v > b and b or v) end

function P.new()
  local s = { anchor = 1, sail = 0.15, yard = 0, flood = 0.12, speed = 0, dist = 0,
    fish = 0, netp = 0, pick = 0, stage = 1, leg = 0, passed = 0, surge = 0, t = 0, roll = 0, voyage = 1, dropping = false, flash = 0, nextBolt = 3 }
  local first = D.stages[1]
  s.cur = { wind = first.wind, windDir = first.windDir, leak = first.leak, roll = first.roll,
    rain = first.rain, bolt = first.bolt,
    top = { unpack(first.top) }, bottom = { unpack(first.bottom) }, sea = { unpack(first.sea) } }
  return s
end

function P.match(s) return clamp(math.cos(s.yard - s.cur.windDir), 0, 1) end

-- あなたの連続ピタリ数に合わせて、船足の勢い 0..1 を寄せる
function P.surge(s, streak, dt)
  local S = D.surge
  local want = clamp((streak - S.from) / (S.full - S.from), 0, 1)
  if want > s.surge then s.surge = math.min(want, s.surge + dt * S.rise)
  else s.surge = math.max(want, s.surge - dt * S.fall) end
end

-- いま使える持ち場か(網は漁場にいる間だけ)
-- 今その持ち場の仕事に意味があるか。意味の無い持ち場は名札も出さず、誰も立たない
function P.has(s, id)
  if id == "net" then return s.fishing == true end
  if id == "capstan" then -- 港で錨を上げるときと、宝箱を引き上げるときだけ
    return s.salvaging == true or (s.stage == 1 and not s.dropping and not s.card)
  end
  return true
end

-- 力 power の一押し
function P.push(s, id, power)
  local E = D.effect
  if id == "net" then
    if s.fishing then s.netp = s.netp + power * E.net end
  elseif id == "capstan" then
    if s.salvaging then s.lift = clamp(s.lift + power * E.chest, 0, 1)
    elseif not s.dropping and not s.card then s.anchor = clamp(s.anchor - power * E.anchor, 0, 1) end
  elseif id == "halyard" then
    s.sail = clamp(s.sail + power * E.sail, 0, 1)
  elseif id == "pump" then
    s.flood = clamp(s.flood - power * E.pump, 0, 1)
  elseif id == "stomp" then
    local diff = s.cur.windDir - s.yard
    s.yard = s.yard + clamp(diff, -power * E.yard, power * E.yard)
  end
end

-- いま向かっている(港にいるなら次に向かう)行き先
function P.route(s)
  local R = D.voyage.routes
  return R[(s.voyage - 1 + s.pick) % #R + 1]
end

-- 航路のどこまで来たか 0..1
function P.progress(s)
  if s.stage == 1 then return 0 end
  local total = 0
  for i = 2, #D.stages do total = total + D.stages[i].len end
  return math.min(1, (s.passed + s.leg) / total), total
end

local function setStage(s, i)
  s.stage, s.leg = i, 0
end

local function depart(s)
  setStage(s, 2)
  s.fish = 0
  s.passed, s.sighted, s.arrived, s.card = 0, false, false, nil
  s.trip = { time = 0, flood = 0, streak = 0, hits = 0, cpu = false }
  s.hoist, s.event = D.shout.answerAt + D.shout.answerDur, "depart"
end

local function arrive(s)
  local r, t = P.route(s), s.trip
  s.card = { voyage = s.voyage, to = r.to,
    why = t.chest and r.why .. " ・ 宝箱を持ち帰った"
      or t.sang and r.why .. " ・ 客も歌っていた"
      or (s.saved or 0) > 0 and ("%s ・ %d人を助けた"):format(r.why, s.saved) or r.why,
    fear = t.home and math.floor(t.scared + 0.5) or nil, time = t.time, flood = t.flood,
    streak = t.streak, hits = t.hits, cpu = t.cpu,
    fish = t.fishing and math.floor(t.fish * D.fishing.count + 0.5) or nil }
  s.cardT, s.cheer, s.nextCheer = 0, D.voyage.cheer, 0
  setStage(s, 1)
  s.dropping, s.arrived, s.voyage = true, true, s.voyage + 1
  s.event = "arrive"
end

-- 海を進む。抜けた距離で天気が変わり、最後の海を抜けたら到着
local function sailOn(s, dt)
  local t = s.trip
  t.time, t.flood = t.time + dt, math.max(t.flood, s.flood)
  s.leg = s.leg + s.speed * dt
  if not s.sighted and P.progress(s) >= D.voyage.sightAt then
    s.sighted, s.banner, s.event = true, D.voyage.banner, "sight"
  end
  local len = D.stages[s.stage].len
  if s.leg < len then return end
  if s.stage == #D.stages then
    arrive(s)
  else
    s.passed = s.passed + len
    setStage(s, s.stage + 1)
  end
end

function P.update(s, dt)
  s.t = s.t + dt
  s.cheer = math.max(0, (s.cheer or 0) - dt)
  s.hoist = math.max(0, (s.hoist or 0) - dt)
  s.banner = math.max(0, (s.banner or 0) - dt)
  if s.card then
    s.cardT = s.cardT + dt
    if s.cardT > D.voyage.cardDelay + D.voyage.cardTime then s.card = nil end
  end
  if s.stage == 1 then
    if s.dropping then
      s.anchor = clamp(s.anchor + dt / 3, 0, 1)
      if s.anchor >= 1 then s.dropping = false end
    elseif s.anchor <= 0 then
      depart(s)
    end
  else
    sailOn(s, dt)
  end

  -- 天気はじわっと移る
  local st = D.stages[s.weather or s.stage]
  local c, k = s.cur, math.min(1, dt * 0.35)
  for _, key in ipairs({ "wind", "windDir", "leak", "roll", "rain", "bolt" }) do
    c[key] = c[key] + (st[key] - c[key]) * k
  end
  for _, key in ipairs({ "top", "bottom", "sea" }) do
    for i = 1, 3 do c[key][i] = c[key][i] + (st[key][i] - c[key][i]) * k end
  end

  s.sail = clamp(s.sail - D.effect.sailSlip * dt, 0, 1)
  local load = s.stage > 1 and s.fish or 0 -- 積んだ魚の重さ
  s.flood = clamp(s.flood + (c.leak + load * D.fishing.leak) * dt, 0, 1)
  s.speed = (s.anchor > 0.02 or s.heave) and 0 or c.wind * s.sail * P.match(s) * (1 - 0.6 * s.flood) * (1 + D.surge.max * s.surge)
    * (1 - D.fishing.drag * load)
  s.dist = s.dist + s.speed * dt
  s.roll = c.roll * math.sin(s.t * 0.9) + c.roll * 0.25 * math.sin(s.t * 2.3 + 1)

  -- 稲光
  s.flash = math.max(0, s.flash - dt * 3)
  if c.bolt > 0.6 then
    s.nextBolt = s.nextBolt - dt
    if s.nextBolt <= 0 then
      s.flash, s.nextBolt = 1, 2 + math.random() * 5
      s.boltX = 80 + math.random() * 1120
    end
  end
end

return P
