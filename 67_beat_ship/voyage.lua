-- 航海の物語: 水平線の灯り・航路の目印・航海日誌
local D = require("defs")
local ship = require("ship")
local music = require("music")
local V = {}
local lg, sin = love.graphics, math.sin
local LOG = "logbook.tsv"
local KEYS = { "voyage", "to", "why", "time", "flood", "streak", "hits", "cpu", "fish", "fear" }
local near, shown = 0, 0 -- 陸の大きさと濃さ(じわっと変わる)

-- 行き先の陸と灯台。右の水平線から、近づくほど大きくせり上がる
function V.update(s, dt)
  local moored = s.stage == 1 and s.arrived
  local p = moored and 1 or ship.progress(s)
  local want = (moored or p > 0.12) and 1 or 0
  shown = shown + (want - shown) * math.min(1, dt * 1.5)
  if want == 1 then near = near + (p - near) * math.min(1, dt * 2) end
  if want == 0 and shown < 0.01 then near = 0 end
end

function V.land(s)
  if shown < 0.01 then return end
  local k = near * near
  local w, h, base = 60 + 560 * k, 8 + 150 * k, 505
  local x0, top = 1280 - w, 475 - h
  local dim = 0.35 + 0.65 * (1 - k) -- 遠いほど空の色に溶ける
  local c, sky = { 0.10, 0.13, 0.17 }, s.cur.bottom
  lg.setColor(c[1] + (sky[1] - c[1]) * dim * 0.6, c[2] + (sky[2] - c[2]) * dim * 0.6,
    c[3] + (sky[3] - c[3]) * dim * 0.6, shown)
  local ridge = { { 0, 0 }, { 0.2, 0.34 }, { 0.38, 0.3 }, { 0.6, 0.72 }, { 0.82, 0.86 }, { 1, 1 } }
  for i = 1, #ridge - 1 do
    local a, b = ridge[i], ridge[i + 1]
    lg.polygon("fill", x0 + a[1] * w, 475 - a[2] * h, x0 + b[1] * w, 475 - b[2] * h,
      x0 + b[1] * w, base, x0 + a[1] * w, base)
  end
  -- 町の窓
  for i = 1, math.floor(46 * near * near) do
    local u = (i * 0.618) % 1
    local height = u < 0.2 and u * 1.7 or u * 0.9
    local y = 475 - h * height * ((i * 0.37) % 1) - 3
    lg.setColor(1, 0.78, 0.38, shown * (0.65 + 0.35 * sin(s.t * 2 + i * 3)))
    lg.rectangle("fill", x0 + u * w, y, 2 + 2 * k, 2 + 2 * k)
  end
  -- 灯台
  local x, th = math.min(1252, x0 + w * 0.9), 6 + 44 * k
  local y = top + h * 0.08 - th
  lg.setColor(0.86, 0.84, 0.80, shown * (0.4 + 0.6 * k))
  lg.polygon("fill", x - 2 - 5 * k, y + th, x - 1 - 3 * k, y, x + 1 + 3 * k, y, x + 2 + 5 * k, y + th)
  local blink = 0.5 + 0.5 * sin(s.t * 2.4)
  for i = 4, 1, -1 do
    lg.setColor(1, 0.86, 0.5, shown * (i == 1 and 1 or 0.07 + 0.09 * blink))
    lg.circle("fill", x, y, (i == 1 and 2.5 + 3 * k or i * (4 + 7 * k) * (0.7 + 0.5 * blink)))
  end
end

-- 勢いに乗っているときの、船首のしぶきと船尾の航跡
function V.wake(s)
  local k = s.speed > 0 and s.surge or 0
  if k < 0.02 then return end
  for i = 1, math.floor(70 * k) do
    local u, r = (s.t * 1.4 + i * 0.618) % 1, (i * 0.377) % 1
    lg.setColor(0.92, 0.97, 1, (0.4 + 0.5 * k) * (1 - u))
    if i % 2 == 0 then -- 航跡
      lg.ellipse("fill", 200 - u * 230, 512 + r * 26 + sin(u * 9 + i) * 4, 5 + u * 14, 2 + u * 2)
    else -- しぶき(舳先から後ろへ弧を描く)
      lg.circle("fill", 1178 - u * (40 + r * 90), 512 - sin(u * math.pi) * (18 + r * 46 * k), 1.5 + r * 2.5)
    end
  end
end

local function clockText(sec) return ("%d分%02d秒"):format(math.floor(sec / 60), math.floor(sec % 60)) end

-- 帆や旗に重なっても読めるように、文字の幅に合わせた下地
local function backing(text, str, size, y, h)
  text("", 0, 0, size)
  local w = math.max(300, lg.getFont():getWidth(str) + 28)
  lg.setColor(0.04, 0.05, 0.09, 0.55)
  lg.rectangle("fill", 640 - w / 2, y, w, h, 8, 8)
end

-- 上の中央: 行き先と、あとどのくらいか
function V.hud(s, text)
  local r = ship.route(s)
  if s.stage == 1 then
    local line = s.dropping and ("%s に着いた! 錨を下ろせ"):format(s.card and s.card.to or "")
      or ("%s へ — %s。錨を上げて出港(Tab で行き先)"):format(r.to, r.why)
    backing(text, line, 16, 46, 28)
    text(line, 340, 50, 16, { 1, 0.93, 0.75 }, "center", 600)
  else
    local p = ship.progress(s)
    local x, y, w = 500, 54, 280
    local line = ("%s へ — %s"):format(r.to, r.why)
    backing(text, line, 12, 47, 34)
    lg.setColor(0, 0, 0, 0.4)
    lg.rectangle("fill", x, y, w, 4, 2, 2)
    lg.setColor(1, 0.86, 0.45)
    lg.rectangle("fill", x, y, w * p, 4, 2, 2)
    if s.surge > 0.02 then
      lg.setColor(1, 0.86, 0.45, 0.35 * s.surge)
      lg.rectangle("fill", x, y - 3, w * p, 10, 5, 5)
      local boost = ("歌が乗っている  船足 +%d%%"):format(s.surge * D.surge.max * 100 + 0.5)
      backing(text, boost, 16, 84, 26)
      text(boost, 340, 87, 16,
        { 1, 0.86, 0.45, math.min(1, s.surge * 3) }, "center", 600)
      lg.setColor(1, 0.86, 0.45)
    end
    lg.circle("line", x + w + 8, y + 2, 5)
    lg.polygon("fill", x + w * p - 6, y - 1, x + w * p + 8, y - 1, x + w * p, y - 11)
    text(line, 340, y + 8, 12, { 1, 0.93, 0.75 }, "center", 600)
  end
  if (s.hoist or 0) > 0 then
    local line = D.shout.lines[music.lyricsId()]
    local answer = s.hoist <= D.shout.answerDur
    love.graphics.setColor(0.08, 0.12, 0.2, 0.75 * math.min(1, s.hoist * 3))
    love.graphics.rectangle("fill", 440, 140, 400, 46, 10, 10)
    text(answer and line.answer or line.call, 340, 146, 28,
      { 1, 0.93, 0.75, math.min(1, s.hoist * 3) }, "center", 600)
  end
  if (s.banner or 0) > 0 and s.stage > 1 then
    text("灯りが見えたぞ!", 340, 108, 28, { 1, 0.86, 0.45, math.min(1, s.banner) }, "center", 600)
  end
end

local function panelBox(x, y, w, h, a)
  lg.setColor(0.93, 0.87, 0.72, 0.96 * a)
  lg.rectangle("fill", x, y, w, h, 6, 6)
  lg.setColor(0.35, 0.22, 0.12, a)
  lg.setLineWidth(2)
  lg.rectangle("line", x + 7, y + 7, w - 14, h - 14, 4, 4)
  lg.setLineWidth(1)
end

-- 紙の上の文字(影なし)
local function ink(text, str, x, y, size, w, align, a)
  text("", 0, 0, size) -- 書体を合わせる
  lg.setColor(0.2, 0.12, 0.07, a or 1)
  lg.printf(str, x, y, w, align or "center")
end

-- 着いたときの1枚
function V.card(s, text)
  local c = s.card
  if not c or s.cardT < D.voyage.cardDelay then return end
  local a = math.min(1, (s.cardT - D.voyage.cardDelay) * 2)
  local x, y, w = 430, 130, 420
  local extra = (c.fish and 28 or 0) + (c.fear and 28 or 0)
  panelBox(x, y, w, 270 + extra, a)
  ink(text, ("航海日誌 %d枚目%s"):format(c.voyage, c.cpu and "(CPU も操作)" or ""), x, y + 20, 12, w, nil, a)
  ink(text, c.to .. " 着", x, y + 42, 28, w, nil, a)
  ink(text, c.why, x, y + 82, 16, w, nil, a)
  local rows = { { "かかった時間", clockText(c.time) },
    { "いちばん深い浸水", ("%d%%"):format(c.flood * 100 + 0.5) },
    { "あなたのピタリ", c.hits .. "回" }, { "いちばん長い連続", c.streak .. "回" } }
  if c.fish then table.insert(rows, 1, { "持ち帰った魚", c.fish .. "匹" }) end
  if c.fear then rows[#rows + 1] = { "客がおびえていた時間", c.fear .. "秒" } end
  for i, row in ipairs(rows) do
    ink(text, row[1], x + 60, y + 94 + i * 28, 16, 200, "left", a)
    ink(text, row[2], x + w - 200, y + 94 + i * 28, 16, 140, "right", a)
  end
  ink(text, "Enter で閉じる ・ J で日誌をめくる", x, y + 238 + extra, 12, w, nil, a)
end

local function lines()
  local list = {}
  if love.filesystem.getInfo(LOG) then
    for line in love.filesystem.lines(LOG) do list[#list + 1] = line end
  end
  return list
end

function V.count() return #lines() end

function V.save(c)
  local row = {}
  for i, k in ipairs(KEYS) do row[i] = tostring(c[k]):gsub("[\t\n]", " ") end
  love.filesystem.append(LOG, table.concat(row, "\t") .. "\n")
end

-- J: これまでの航海(新しい順)
function V.book(text)
  local list = lines()
  local x, y, w = 330, 110, 620
  panelBox(x, y, w, 80 + math.max(1, math.min(#list, D.voyage.bookRows)) * 24 + 30, 1)
  ink(text, "航海日誌", x, y + 20, 28, w)
  if #list == 0 then ink(text, "まだ1枚もない", x, y + 74, 16, w) end
  for i = 1, math.min(#list, D.voyage.bookRows) do
    local f = {}
    for v in (list[#list - i + 1] .. "\t"):gmatch("([^\t]*)\t") do f[#f + 1] = v end
    ink(text, ("%s. %s  %s  浸水%d%%  ピタリ%s(連続%s)%s"):format(f[1], f[2], clockText(tonumber(f[4])),
      tonumber(f[5]) * 100 + 0.5, f[7], f[6], f[8] == "true" and "  CPU" or "") .. (tonumber(f[9]) and ("  魚" .. f[9]) or "")
      .. (tonumber(f[10]) and ("  客" .. f[10] .. "秒") or ""),
      x + 30, y + 50 + i * 24, 16, w - 60, "left")
  end
  ink(text, "J で閉じる", x, y + 80 + math.max(1, math.min(#list, D.voyage.bookRows)) * 24, 12, w)
end

return V
