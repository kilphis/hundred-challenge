-- 計器・操作ヒント・判定の文字
local D = require("defs")
local music = require("music")
local ship = require("ship")
local panel = require("panel")
local voyage = require("voyage")
local U = {}
local lg = love.graphics
local fonts = {}
local fontData
local pops = {}
local WORD = { perfect = { "ピタリ", { 1, 0.86, 0.3 } }, good = { "よし", { 0.6, 0.95, 0.6 } },
  off = { "ずれ", { 0.75, 0.75, 0.8 } } }

function U.load()
  local data
  for _, path in ipairs({ "/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc",
    "/System/Library/Fonts/Hiragino Sans GB.ttc" }) do
    local fh = io.open(path, "rb")
    if fh then
      data = love.filesystem.newFileData(fh:read("*a"), "jp.ttc")
      fh:close()
      break
    end
  end
  fontData = data
  for _, size in ipairs({ 12, 16, 28 }) do U.font(size) end
end

-- 大きさごとのフォント。まだ作っていない大きさはその場で作る
function U.font(size)
  if not fonts[size] then
    fonts[size] = fontData and lg.newFont(fontData, size) or lg.newFont(size)
  end
  return fonts[size]
end

function U.pop(grade, d, x, y)
  local side = grade ~= "perfect" and (d < 0 and "(早い)" or "(遅い)") or ""
  pops[#pops + 1] = { grade = grade, text = WORD[grade][1] .. side, x = x, y = y, t = 0 }
end

function U.update(dt)
  for i = #pops, 1, -1 do
    pops[i].t = pops[i].t + dt
    if pops[i].t > 0.8 then table.remove(pops, i) end
  end
end

local function text(str, x, y, size, color, align, w)
  lg.setFont(U.font(size))
  lg.setColor(0, 0, 0, 0.55)
  lg.printf(str, x + 1, y + 1, w or 400, align or "left")
  lg.setColor(color or { 1, 1, 1 })
  lg.printf(str, x, y, w or 400, align or "left")
end

U.text = text

-- 左下: いまの歌詞と歌手
function U.vocalTag(str)
  text(str, 10, lg.getHeight() - 20, 12, { 1, 1, 1, 0.75 }, "left", 700)
  lg.setColor(1, 1, 1)
end

-- 左下(歌のラベルの上): いま歌っている替え詞
function U.verseTag(str)
  text(str, 10, lg.getHeight() - 40, 15, { 1, 0.92, 0.7, 0.9 }, "left", 900)
  lg.setColor(1, 1, 1)
end

-- 右上: CPU プレイ中かどうか
function U.cpuTag(on)
  local str = on and "CPU が操作中 ・ C で自分に戻す" or "C で CPU に任せる"
  if on then
    lg.setColor(0.04, 0.05, 0.09, 0.55)
    lg.rectangle("fill", 1010, 12, 258, 28, 8, 8)
  end
  text(str, 1010, 17, on and 16 or 12, on and { 0.6, 0.95, 1 } or { 0.9, 0.9, 0.9, 0.7 }, "center", 258)
end

function U.youTag(x, y) text("あなた", x - 40, y - 66, 12, { 1, 0.85, 0.8 }, "center", 80) end

local function gauge(i, label, v, color)
  local y = 18 + i * 22
  text(label, 20, y - 3, 12)
  lg.setColor(0, 0, 0, 0.4)
  lg.rectangle("fill", 100, y, 150, 9, 4, 4)
  lg.setColor(color)
  if v > 0.02 then lg.rectangle("fill", 100, y, 150 * math.max(0, math.min(1, v)), 9, 4, 4) end
end

-- 航路・知らせ・航海日誌(いちばん手前に描く)
function U.voyage(s, book)
  voyage.hud(s, text)
  if book then voyage.book(text) else voyage.card(s, text) end
  lg.setColor(1, 1, 1)
end

function U.draw(s, station, view)
  lg.setColor(0.04, 0.05, 0.09, 0.4)
  lg.rectangle("fill", 10, 10, 256, 160, 10, 10)
  gauge(0, "錨(下り)", s.anchor, { 0.65, 0.7, 0.8 })
  gauge(1, "帆", s.sail, { 0.95, 0.9, 0.75 })
  gauge(2, "帆桁の合い", ship.match(s), { 0.95, 0.7, 0.35 })
  gauge(3, "浸水", s.flood, { 0.35, 0.7, 0.9 })
  gauge(4, "速さ", s.speed, { 0.55, 0.9, 0.55 })
  text(("進んだ距離 %.0f   %d度目の航海   J 日誌"):format(s.dist * 10, s.voyage), 20, 138, 12)

  text(D.stages[s.weather or s.stage].name, 440, 12, 28, nil, "center", 400)

  if station then
    panel.draw(station, view, music.streak(station), text)
  else
    text("A/D で歩く ・ 梯子で W/S ・ 持ち場に立つと作業開始 ・ Esc で終了", 240, 690, 16, nil, "center", 800)
  end

  -- 持ち場の名札
  for _, id in ipairs(D.order) do
    local st = D.stations[id]
    local y = st.floor == 1 and 454 or 590
    if id == "pump" then y = 612 end
    if ship.has(s, id) then
      text(st.name, st.x - 80, (st.floor == 1 and 442 or y) + s.fish * D.fishing.sink, 12,
        id == station and { 1, 0.86, 0.3 } or { 0.95, 0.9, 0.8 }, "center", 160)
    end
  end

  for _, p in ipairs(pops) do
    local c = WORD[p.grade][2]
    -- 大きく出て一瞬で縮む(「ずれ」は膨らませない)
    local punch = p.grade == "off" and 0 or D.fx.textPunch * math.max(0, 1 - p.t / D.fx.textPunchTime)
    local size = p.grade == "perfect" and 28 or 16
    lg.push()
    lg.translate(p.x, p.y - 90 - p.t * 40 + size / 2)
    lg.scale(1 + punch)
    text(p.text, -100, -size / 2, size, { c[1], c[2], c[3], 1 - p.t / 0.8 }, "center", 200)
    lg.pop()
  end
end

return U
