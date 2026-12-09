-- ピタリ・良しのとき、持ち場の道具そのものが反応する。数値は defs の D.react
local D = require("defs")
local grow = require("grow")
local R = {}
local lg, sin, cos, exp, pi = love.graphics, math.sin, math.cos, math.exp, math.pi
local W, X = D.world, D.react
local state = {} -- id -> { t = 叩いてからの秒, k = 強さ, x = 叩いた場所 }

function R.reset() state = {}; grow.reset() end

function R.hit(id, grade, x)
  local k = X.strength[grade] * grow.boost(id)
  if k > 0 then state[id] = { t = 0, k = k, x = x } end
end

function R.update(dt)
  grow.update(dt)
  for id, r in pairs(state) do
    r.t = r.t + dt
    if r.t > X.life then state[id] = nil end
  end
end

local function fade(r) return r.k * math.max(0, 1 - r.t / X.life) end

-- ===== 道具の形を変える(draw_world・crew から呼ぶ) =====

-- 踏み鳴らし: 場所 x の板がいま何 px 浮くか(上が負)
function R.lift(x)
  local r = state.stomp
  if not r then return 0 end
  local d = math.abs(x - r.x)
  local t = r.t - d / X.deck.speed
  if t <= 0 or t >= X.deck.hop then return 0 end
  return -r.k * X.deck.height * sin(pi * t / X.deck.hop) * math.max(0, 1 - d / X.deck.reach)
end

-- 帆の綱: 光が帆に着いてからの、帆のふくらみの増減と白さ
function R.sail()
  local r = state.halyard
  if not r or r.t < X.rope.travel then return 0, 0 end
  local t = r.t - X.rope.travel
  local e = r.k * exp(-t / X.rope.decay)
  return X.rope.snap * e * cos(t * 24), e
end

-- 帆の綱の震え。u は 0(甲板)..1(帆)
function R.ropeShake(u)
  local r = state.halyard
  if not r then return 0 end
  return sin(u * pi) * sin(u * 14 - r.t * 50) * X.rope.shake * fade(r)
end

-- 巻き上げ機: 錨のはね (dx, dy)
function R.anchor()
  local r = state.capstan
  if not r then return 0, 0 end
  local e = r.k * exp(-r.t / 0.14)
  return sin(r.t * 55) * 5 * e, -10 * e
end

-- ===== 手前に重ねる光と水 =====

local function glow(r, g, b, a, x, y, rad)
  lg.setColor(r, g, b, a * 0.35)
  lg.circle("fill", x, y, rad * 2)
  lg.setColor(r, g, b, a)
  lg.circle("fill", x, y, rad)
end

-- 折れ線 pts の長さの割合 u の点
local function along(pts, u)
  local len, total = {}, 0
  for i = 1, #pts - 1 do
    len[i] = math.sqrt((pts[i + 1][1] - pts[i][1]) ^ 2 + (pts[i + 1][2] - pts[i][2]) ^ 2)
    total = total + len[i]
  end
  local rest = math.min(math.max(u, 0), 1) * total
  for i = 1, #len do
    if rest <= len[i] or i == #len then
      local k = len[i] > 0 and rest / len[i] or 0
      return pts[i][1] + (pts[i + 1][1] - pts[i][1]) * k, pts[i][2] + (pts[i + 1][2] - pts[i][2]) * k
    end
    rest = rest - len[i]
  end
end

-- 光の玉が尾を引いて pts を進む
local function runner(pts, u, c, a, rad)
  for i = 0, 7 do
    local v = u - i * 0.035
    if v >= 0 and v <= 1 then
      local x, y = along(pts, v)
      glow(c[1], c[2], c[3], a * (1 - i / 8), x, y, rad * (1 - i / 12))
    end
  end
end

local DRAW = {}

function DRAW.capstan(r, s, spin)
  local x, y, a = D.stations.capstan.x, W.deckY - 36, fade(r)
  glow(1, 0.75, 0.3, 0.55 * a, x, y, 15)
  -- 腕の先が回った跡
  lg.setLineWidth(5)
  for i = 0, 3 do
    local to = spin + i * pi / 2
    for j = 1, 8 do
      local a1, a2 = to - j * 0.13, to - (j - 1) * 0.13
      lg.setColor(1, 0.86, 0.4, a * (1 - j / 9))
      lg.line(x + cos(a1) * 46, y + sin(a1) * 9, x + cos(a2) * 46, y + sin(a2) * 9)
    end
  end
  -- 鎖を伝う光と、水際のしぶき
  local dx, dy = R.anchor()
  local ay = 450 + s.anchor * 245
  local chain = { { x + 12, W.deckY - 24 }, { 1200, 392 }, { 1232 + dx, ay - 24 + dy } }
  runner(chain, r.t / X.chain.travel, { 1, 0.84, 0.35 }, r.k, 7)
  local t = r.t - X.chain.travel * 0.7
  if t > 0 then
    lg.setColor(0.85, 0.95, 1, a)
    for i = -4, 4 do
      lg.circle("fill", 1220 + i * 7 + i * t * 60, 500 - (150 - math.abs(i) * 18) * t + 420 * t * t, 3)
    end
  end
end

function DRAW.halyard(r, s)
  local top = 300 - s.sail * 200
  local rope = { { 664, W.deckY - 6 }, { 650, top } }
  runner(rope, r.t / X.rope.travel, { 1, 0.95, 0.75 }, r.k, 6)
  local _, e = R.sail()
  if e < 0.02 then return end
  -- 帆から押し出される風
  local t = r.t - X.rope.travel
  local half = 130 * (0.3 + 0.7 * math.abs(cos(s.yard)))
  local mid = (top + 340) / 2
  lg.setLineWidth(3)
  for i = -2, 2 do
    local x = 640 + half + 30 + t * 260 + (2 - math.abs(i)) * 14
    local y = mid + i * (340 - top) * 0.22
    lg.setColor(0.95, 0.98, 1, e)
    lg.line(x, y, x + 34, y - 3)
  end
end

function DRAW.pump(r)
  local px, py, a = D.stations.pump.x, W.deckY + 24, fade(r)
  local P = X.pipe
  local pipe = { { px, W.holdY - 6 }, { px, py }, { P.outX, P.outY } }
  runner(pipe, r.t / P.travel, { 0.55, 0.88, 1 }, r.k, 7)
  local t = r.t - P.travel * 0.8
  if t <= 0 then return end
  -- 舷側から噴き出す水
  for i = 0, 26 do
    local u = t - i * 0.011
    if u > 0 then
      local sp = 1 + (i % 5 - 2) * 0.09
      lg.setColor(0.7, 0.9, 1, a * (1 - i / 34))
      lg.circle("fill", P.outX + 230 * sp * u, P.outY - 190 * sp * u + 640 * u * u, 2 + 6 * r.k * (1 - i / 30))
    end
  end
end

function DRAW.stomp(r)
  local a = fade(r)
  -- 板の継ぎ目から船倉へ落ちるほこり
  for i = -7, 7 do
    local x = r.x + i * 24 + (i % 3) * 5
    local t = r.t - math.abs(i) * 24 / X.deck.speed - (i % 4) * 0.015
    if t > 0 and x > 220 and x < 1080 then
      lg.setColor(0.92, 0.82, 0.62, a)
      local y = W.deckY + 16 + 260 * t * t + 40 * t
      lg.setLineWidth(2)
      lg.line(x, y, x, y + 5 + t * 18)
      lg.circle("fill", x + 4, y - 7, 1.8)
    end
  end
end

function DRAW.net(r) -- 光が引き綱をたぐり寄せられる
  local u = math.min(1, r.t / 0.2)
  local x, y
  if u < 0.5 then x, y = 76 + 112 * u, 470 - 148 * u
  else x, y = 132 + 208 * (u - 0.5), 396 + 44 * (u - 0.5) end
  glow(0.75, 0.92, 1, fade(r), x, y, 5 + 3 * r.k)
end

-- 船の変形の中で呼ぶ
function R.draw(s, spin)
  grow.draw(s, R.lift)
  for _, id in ipairs(D.order) do
    if state[id] then DRAW[id](state[id], s, spin) end
  end
  lg.setLineWidth(1)
end

return R
