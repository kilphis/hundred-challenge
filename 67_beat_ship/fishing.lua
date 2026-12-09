-- 漁に出る: 航路の途中の漁場で船を止め、網を手繰る。獲るほど沈むので、引き返し時は自分で決める(R)
local D = require("defs")
local ship = require("ship")
local crew = require("crew")
local music = require("music")
local F = {}
local X = D.fishing
local t = 0 -- 漁場に着いてからの秒

local function say(s, str, sec) s.fishMsg, s.fishMsgT = str, sec or 2.5 end

function F.count(load) return math.floor(load * X.count + 0.5) end

local function open(s, on)
  s.fishing, s.heave = on, on
  music.setOpen("net", on)
  crew.refresh()
end

function F.reset() t = 0; music.setOpen("net", false) end

local function start(s)
  s.trip.fishing, s.trip.fish = true, 0
  s.fish, s.netp, t = 0, 0, 0
  open(s, true)
  say(s, "漁場だ! 船尾で網を手繰れ", 4)
  music.shout()
end

-- 網をしまって港へ
function F.back(s)
  if not s.fishing then return end
  open(s, false)
  print(("漁: 漁場に%.0f秒、%d匹、浸水%d%%で引き返し"):format(t, F.count(s.fish), s.flood * 100))
  s.weather, s.netp = nil, 0
  say(s, s.fish >= 1 and "船倉がいっぱいだ! 帆を張って帰ろう" or "網を上げた。帆を張って帰ろう", 4)
  music.shout()
end

function F.update(s, dt)
  s.fishMsgT = math.max(0, (s.fishMsgT or 0) - dt)
  s.landed = nil
  -- 港では、日誌を閉じたあとに荷揚げ
  if s.stage == 1 then
    if not s.card and (s.fish or 0) > 0 then s.fish = math.max(0, s.fish - dt / X.unload) end
    return
  end
  if not s.trip.fishing and ship.route(s).goal == "fishing" and ship.progress(s) >= X.at then start(s) end
  if not s.trip.fishing then return end

  if s.fishing then
    t = t + dt
    for _, w in ipairs(X.weather) do
      if t >= w.at then
        if s.weather and s.weather ~= w.stage then say(s, D.stages[w.stage].name .. "が来た", 3) end
        s.weather = w.stage
      end
    end
    if s.netp >= 1 then
      s.netp = 0
      local gain = math.min(X.catch, 1 - s.fish)
      s.fish, s.landed = s.fish + gain, gain
      say(s, ("ひと網 %d匹!"):format(F.count(gain)), 1.6)
      music.shout()
    end
  end

  -- 浸水が深いと、積んだ魚が流される
  if s.flood > X.spillAt and s.fish > 0 then
    s.fish = math.max(0, s.fish - (s.flood - X.spillAt) * X.spill * dt)
    say(s, "水をかぶって魚が流される! ポンプだ", 0.5)
  end
  s.trip.fish = s.fish
  if s.fishing and s.fish >= 1 then F.back(s) end
end

return F
