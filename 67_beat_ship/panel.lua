-- 画面下の操作パネル。白 = お手本(拍に合わせて動く)、金 = 自分の入力(大きさと文言は defs)
local D = require("defs")
local music = require("music")
local ring = require("ring")
local P = {}
local lg = love.graphics
local sin, cos, pi, min, max = math.sin, math.cos, math.pi, math.min, math.max
local C, W = D.panel, D.work
local GOLD, WHITE, DIM = { 1, 0.8, 0.3 }, { 0.95, 0.97, 1 }, { 0.6, 0.66, 0.78 }

local function col(c, a) lg.setColor(c[1], c[2], c[3], a or 1) end
local function smooth(t) return t * t * (3 - 2 * t) end

-- 矢じり。(x,y) が先端、a が向き
local function head(x, y, a, size)
  lg.polygon("fill", x, y, x - cos(a - 0.6) * size, y - sin(a - 0.6) * size,
    x - cos(a + 0.6) * size, y - sin(a + 0.6) * size)
end

local function arrow(x, y0, y1, w)
  local a = y1 > y0 and pi / 2 or -pi / 2
  lg.setLineWidth(w)
  lg.line(x, y0, x, y1 - sin(a) * 6)
  head(x, y1, a, 9)
end

-- お手本の手(押している間は中まで塗る)
local function hand(x, y, pressed)
  col(WHITE, 0.25)
  lg.circle("fill", x, y, pressed and 11 or 13)
  col(WHITE)
  lg.setLineWidth(2)
  lg.circle("line", x, y, pressed and 7 or 9)
  if pressed then lg.circle("fill", x, y, 5) end
end

local function mouseIcon(x, y, needsButton, down)
  local w, h = 28, 42
  if needsButton then
    col(down and GOLD or WHITE, down and 1 or 0.45)
    lg.rectangle("fill", x - w / 2 + 2, y - h / 2 + 2, w / 2 - 3, 15, 5, 5)
  end
  col(down and GOLD or WHITE)
  lg.setLineWidth(2)
  lg.rectangle("line", x - w / 2, y - h / 2, w, h, 13, 13)
  lg.line(x, y - h / 2, x, y - h / 2 + 18)
  lg.line(x - w / 2, y - h / 2 + 18, x + w / 2, y - h / 2 + 18)
end

local function keyCap(x, y, w, label, down, text)
  local dy = down and 3 or 0
  col(DIM, 0.6)
  lg.rectangle("fill", x - w / 2, y - 11, w, 27, 6, 6)
  col(down and GOLD or WHITE)
  lg.rectangle("fill", x - w / 2, y - 14 + dy, w, 25, 6, 6)
  text(label, x - w / 2, y - 10 + dy, 12, { 0.1, 0.12, 0.2 }, "center", w)
end

-- k: 狙いの拍からの位置 0..1、b/p: 拍の番号と拍の中の位置、v: 自分の入力(CPU 中は nil)
local DEMO, INPUT = {}, {}

function DEMO.capstan(x, y, k, b, p, v)
  local r = 28
  col(DIM, 0.5)
  lg.setLineWidth(3)
  lg.circle("line", x, y, r, 48)
  for i = 0, 3 do -- ¼周ごとの区切り = 1拍
    local a = i * pi / 2 - pi / 2
    lg.line(x + cos(a) * (r - 5), y + sin(a) * (r - 5), x + cos(a) * (r + 5), y + sin(a) * (r + 5))
  end
  local a = (b % 4 + p) * pi / 2 - pi / 2
  for i = 1, 10 do
    col(WHITE, 0.5 * (1 - i / 11))
    lg.arc("line", "open", x, y, r, a - i * 0.12, a - (i - 1) * 0.12, 3)
  end
  hand(x + cos(a) * r, y + sin(a) * r, true)
  if v and v.p > 0 then
    col(GOLD)
    lg.setLineWidth(5)
    lg.arc("line", "open", x, y, r - 10, -pi / 2, -pi / 2 + v.p * pi / 2, 16)
  end
end

function DEMO.halyard(x, y, k, b, p, v)
  local top, bottom = y - 27, y + 27
  -- 下で止まる → 離して戻す → 掴んで引き下ろす(拍で下に着く)
  local pos, pressed = 1, true
  if k > 0.12 and k <= 0.65 then pos, pressed = 1 - smooth((k - 0.12) / 0.53), false
  elseif k > 0.65 then pos = ((k - 0.65) / 0.35) ^ 2 end
  col({ 0.82, 0.68, 0.44 })
  lg.setLineWidth(4)
  lg.line(x, top - 8, x, bottom + 6)
  col(WHITE, 0.8)
  lg.setLineWidth(3)
  lg.line(x - 16, bottom + 10, x + 16, bottom + 10)
  col(WHITE, 0.5)
  arrow(x - 24, top, bottom, 3)
  hand(x, top + (bottom - top) * pos, pressed)
  col(DIM, 0.4)
  lg.rectangle("fill", x + 20, top, 8, bottom - top, 4, 4)
  if v and v.p > 0 then
    col(GOLD)
    lg.rectangle("fill", x + 20, top, 8, (bottom - top) * v.p, 4, 4)
  end
end

function DEMO.pump(x, y, k, b, p, v)
  local c = cos(pi * (b % 2 + p)) -- 船員のポンプと同じ動き。端 = 拍
  col(DIM, 0.4)
  lg.setLineWidth(2)
  lg.line(x - 26, y - 28, x + 26, y - 28)
  lg.line(x - 26, y + 28, x + 26, y + 28)
  col(WHITE, c < -0.85 and 1 or 0.35)
  arrow(x - 30, y + 6, y - 24, 3)
  col(WHITE, c > 0.85 and 1 or 0.35)
  arrow(x + 30, y - 6, y + 24, 3)
  hand(x, y + c * 28, false)
  if v and v.dir ~= 0 then -- いまの振りの大きさ。端まで届けば数えられる
    col(GOLD, v.p >= 1 and 1 or 0.55)
    arrow(x - 48 + (v.dir > 0 and 96 or 0), y - v.dir * 26, y - v.dir * 26 + v.dir * (14 + 38 * v.p), 5)
  end
end

function DEMO.stomp(x, y, k, b, p, v)
  local lift = k < 0.12 and 0 or sin(pi * min(1, (k - 0.12) / 0.88)) ^ 0.6
  if k > 0.8 then lift = (1 - k) / 0.2 * lift end
  local by = y + 22 - lift * 30
  col(WHITE, 0.5)
  arrow(x - 30, y - 24, y + 18, 3)
  col(WHITE)
  lg.polygon("fill", x - 14, by - 30, x, by - 30, x, by - 10, x - 14, by - 10)
  lg.rectangle("fill", x - 14, by - 12, 32, 12, 5, 5)
  col({ 0.55, 0.38, 0.24 })
  lg.rectangle("fill", x - 16, by - 3, 36, 5, 2, 2) -- 靴底
  col({ 0.82, 0.68, 0.44 })
  lg.rectangle("fill", x - 40, y + 24, 80, 5, 2, 2)
  if k < 0.2 then
    col(GOLD, 1 - k / 0.2)
    lg.setLineWidth(3)
    for _, s in ipairs({ -1, 1 }) do
      local x0 = x + s * (24 + k * 90)
      lg.line(x0, y + 18, x0 + s * 12, y + 10)
    end
  end
  if v and v.down then
    col(GOLD)
    lg.rectangle("fill", x - 40, y + 31, 80, 4, 2, 2)
  end
end

local function mouseOrKey(x, y, v, label, text)
  mouseIcon(x - 36, y - 8, true, v and v.down)
  keyCap(x + 22, y - 6, 52, label, v and v.key, text)
  text("押したまま / キー", x - 70, y + 22, 12, DIM, "center", 140)
end
function INPUT.capstan(x, y, k, b, v, text) mouseOrKey(x, y, v, "SPACE", text) end
function INPUT.halyard(x, y, k, b, v, text) mouseOrKey(x, y, v, "S×3", text) end

function INPUT.pump(x, y, k, b, v, text)
  mouseIcon(x - 36, y - 8, false, false)
  local kb = love.keyboard.isDown
  local up = v and (kb("w") or kb("up")) or (not v and b % 2 == 0 and k < 0.35)
  local dn = v and (kb("s") or kb("down")) or (not v and b % 2 == 1 and k < 0.35)
  keyCap(x + 22, y - 20, 28, "W", up, text)
  keyCap(x + 22, y + 10, 28, "S", dn, text)
  text("ボタン不要", x - 96, y + 22, 12, DIM, "center", 120)
end

function INPUT.stomp(x, y, k, b, v, text)
  local down = (v and v.down) or (not v and k < 0.2)
  mouseIcon(x - 44, y - 8, true, down)
  keyCap(x + 20, y - 6, 72, "SPACE", down, text)
  text("クリックでも", x - 60, y + 22, 12, DIM, "center", 120)
end

function DEMO.net(x, y, k, b, p, v) -- 右手と左手で交互に綱を送る
  col({ 0.82, 0.68, 0.44 })
  lg.setLineWidth(4)
  lg.line(x - 36, y, x + 36, y)
  col(WHITE, 0.5)
  arrow(x - 30, y - 28, y - 8, 3)
  local lead = b % 2
  for i = 0, 1 do
    local pull = (i == lead) and smooth(p) or 1 - smooth(p)
    hand(x - 26 + pull * 52, y + (i == 0 and -6 or 8), i == lead)
  end
end

function INPUT.net(x, y, k, b, v, text)
  local kb = love.keyboard.isDown
  local q = v and kb("q") or (not v and b % 2 == 0 and k < 0.35)
  local e = v and kb("e") or (not v and b % 2 == 1 and k < 0.35)
  keyCap(x - 20, y - 6, 32, "Q", q, text)
  keyCap(x + 20, y - 6, 32, "E", e, text)
  text("交互に", x - 60, y + 22, 12, DIM, "center", 120)
end

-- 巻き上げ機だけは、回す場所そのものを画面の上に示す。
-- 目印は動かさない(回っていると目がそれを追い、拍ではなく矢印の速さでなぞってしまう)。
-- 押している間は消して、自分の手の跡(金)だけを残す
local function guide(v)
  local x, y, r = D.stations.capstan.x, D.world.deckY - 36, C.guideR
  if not (v and v.down) then
    col(WHITE, 0.3)
    lg.setLineWidth(2)
    for i = 0, 2 do
      local a = i * pi * 2 / 3 - pi / 2
      lg.arc("line", "open", x, y, r, a, a + 1.5, 20)
      head(x + cos(a + 1.72) * r, y + sin(a + 1.72) * r, a + 1.72 + pi / 2, 10)
    end
  end
  if v and v.down and v.ang then
    col(GOLD)
    lg.setLineWidth(6)
    lg.arc("line", "open", x, y, r, v.ang - v.signed * pi / 2, v.ang, 20)
  end
end

-- view: work.view の値(CPU 中は nil)、text: draw_ui の文字描き
function P.draw(id, view, streak, text)
  local st = D.stations[id]
  local b, p = music.beatPhase(id)
  local k = (b % st.period + p) / st.period
  b = math.floor(b)
  lg.push("all")
  if id == "capstan" then guide(view) end
  col({ 0.04, 0.05, 0.09 }, 0.82)
  lg.rectangle("fill", C.x, C.y, C.w, C.h, 14, 14)
  local cy = C.y + C.h / 2
  DEMO[id](C.demoX, cy, k, b, p, view)
  text(st.name .. (streak > 1 and ("   ピタリ " .. streak .. " 連続") or ""), C.textX, C.y + 8, 16, GOLD, "left", 360)
  text(st.how, C.textX, C.y + 29, 28, WHITE, "left", 360)
  text(st.sub, C.textX, C.y + 67, 12, DIM, "left", 360)
  INPUT[id](C.inputX, cy, k, b, view, text)
  lg.pop()
  ring.draw(id)
end

return P
