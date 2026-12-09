-- 宝箱のサルベージ: 沈没地点で船を止め、巻き上げ機で海の底から引き揚げる。港に持ち帰ると蓋が開く
local D = require("defs")
local ship = require("ship")
local crew = require("crew")
local music = require("music")
local M = {}
local X = D.salvage
local lg, sin, min, max = love.graphics, math.sin, math.min, math.max
local t = 0 -- 沈没地点に着いてからの秒

local function say(s, str, sec) s.salvMsg, s.salvMsgT = str, sec or 3 end

function M.reset() t = 0 end

local function start(s)
  s.trip.salvage = true
  s.salvaging, s.heave, s.lift, s.chest, t = true, true, 0, "sea", 0
  crew.refresh()
  say(s, "沈没船の真上だ! 巻き上げ機で宝箱を引き揚げろ", 4)
  music.shout()
end

local function raised(s)
  s.salvaging, s.heave, s.weather = false, false, nil
  s.chest, s.chestT, s.trip.chest = "deck", 0, true
  crew.refresh()
  print(("宝箱: %.0f秒で引き揚げ、浸水%d%%"):format(t, s.flood * 100))
  say(s, "宝箱が上がった! 帆を張って持ち帰ろう", 4)
  music.shout()
end

function M.update(s, dt)
  s.salvMsgT = max(0, (s.salvMsgT or 0) - dt)
  if s.chest == "deck" then s.chestT = s.chestT + dt end
  if s.stage == 1 then
    s.openT = (s.arrived and s.chest == "deck") and (s.openT or 0) + dt or nil
    return
  end
  if not s.trip.chest then s.openT = nil end
  if not s.trip.salvage then
    s.chest = nil -- 前の航海の宝箱は港に置いてきた
    if ship.route(s).goal == "salvage" and ship.progress(s) >= X.at then start(s) end
    return
  end
  if not s.salvaging then return end
  t = t + dt
  for _, w in ipairs(X.weather) do
    if t >= w.at then
      if s.weather and s.weather ~= w.stage then say(s, D.stages[w.stage].name .. "が来た。綱が滑る!", 3) end
      s.weather = w.stage
    end
  end
  if s.lift >= 1 then raised(s) return end -- 滑りを引く前に判定する
  s.lift = max(0, s.lift - X.slip * (1 + X.stormSlip * s.cur.rain) * dt)
end

local function box(x, y, open)
  local w, h = 54, 28
  if open > 0 then -- 中の光
    for i = 5, 1, -1 do
      lg.setColor(1, 0.84, 0.35, 0.09 * open)
      lg.circle("fill", x, y - h, i * 17 * open)
    end
  end
  lg.setColor(0.42, 0.24, 0.11)
  lg.rectangle("fill", x - w / 2, y - h, w, h, 3, 3)
  if open > 0 then
    lg.setColor(1, 0.82, 0.28)
    for i = 0, 8 do lg.circle("fill", x - 20 + i * 5, y - h - (i % 3) * 2, 4) end
  end
  -- 蓋(開くと後ろへ起きる)
  lg.push()
  lg.translate(x - w / 2, y - h)
  lg.rotate(-1.9 * open)
  lg.setColor(0.52, 0.31, 0.14)
  lg.rectangle("fill", 0, -13, w, 13, 6, 6)
  lg.setColor(0.86, 0.66, 0.26)
  lg.rectangle("fill", 8, -13, 5, 13)
  lg.rectangle("fill", w - 13, -13, 5, 13)
  lg.pop()
  lg.setColor(0.86, 0.66, 0.26)
  lg.rectangle("fill", x - w / 2 + 8, y - h, 5, h)
  lg.rectangle("fill", x + w / 2 - 13, y - h, 5, h)
  lg.rectangle("fill", x - 5, y - h - 3, 10, 11, 2, 2)
end

-- 甲板の上(船と一緒に揺れる)
function M.deck(s)
  if s.chest ~= "deck" then return end
  local k = min(1, s.chestT / X.swing)
  local x = X.davitX + (X.deckX - X.davitX) * k
  local y = X.topY + (D.world.deckY - X.topY) * k - sin(k * math.pi) * 50
  local open = min(1, max(0, (s.openT or 0) - X.openAt) * 1.5)
  box(x, y, open)
  if open >= 1 then -- 跳ねる金貨
    for i = 1, 36 do
      local u = (s.openT * 0.7 + i * 0.618) % 1
      local dx = ((i * 0.377) % 1 - 0.5) * 190
      lg.setColor(1, 0.85, 0.35, 1 - u)
      lg.ellipse("fill", x + dx * u, y - 30 - sin(u * math.pi) * (60 + 50 * ((i * 0.23) % 1)), 4, 2 + 2 * math.abs(sin(u * 12 + i)))
    end
  end
end

-- 海の中の沈没船と、吊られている宝箱(手前の波より前に描く)
function M.sea(s)
  if not s.salvaging then return end
  local x = X.davitX + sin(s.t * 1.3) * (3 + 20 * s.cur.roll * (1 - s.lift))
  local y = X.bottomY + (X.topY - X.bottomY) * s.lift
  -- 沈没船の肋材
  lg.setColor(0.05, 0.08, 0.10, 0.85)
  lg.setLineWidth(5)
  for i = 0, 3 do lg.arc("line", "open", X.davitX - 70 + i * 30, 735, 40 + i % 2 * 9, math.pi, math.pi * 1.7) end
  lg.line(X.davitX - 120, 712, X.davitX + 70, 706)
  -- 綱
  lg.setColor(0.85, 0.72, 0.46)
  lg.setLineWidth(3)
  lg.line(D.stations.capstan.x + 12, D.world.deckY - 30, X.davitX, 372, x, y - 40)
  lg.line(x - 24, y - 28, x, y - 52, x + 24, y - 28)
  lg.setLineWidth(1)
  box(x, y, 0)
end

function M.hud(s, text)
  if (s.salvMsgT or 0) > 0 then
    text(s.salvMsg, 340, 116, 16, { 1, 0.93, 0.75, min(1, s.salvMsgT) }, "center", 600)
  end
  if not s.salvaging then return end
  local x, y, w = 490, 146, 300
  lg.setColor(0.04, 0.05, 0.09, 0.6)
  lg.rectangle("fill", x - 12, y - 8, w + 24, 38, 8, 8)
  lg.setColor(0, 0, 0, 0.5)
  lg.rectangle("fill", x, y, w, 6, 3, 3)
  lg.setColor(1, 0.82, 0.3)
  lg.rectangle("fill", x, y, w * s.lift, 6, 3, 3)
  text(("宝箱 水面まで あと %d m"):format(math.ceil((1 - s.lift) * X.depth)), x, y + 10, 12, { 1, 0.93, 0.75 }, "center", w)
end

return M
