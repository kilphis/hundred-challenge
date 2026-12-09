-- CPU プレイ: 「あなた」を CPU が動かす。いちばん困っている持ち場へ歩き、拍に合わせて一押しする
local D = require("defs")
local music = require("music")
local crew = require("crew")
local P = {}
local W = D.world

P.on = false
local target, think = nil, 0
local doneBeat, doneId, jit = nil, nil, 0

-- 正規分布の揺れ(秒)。上手さは D.cpu.jitter
local function gauss()
  local u1, u2 = math.max(1e-9, math.random()), math.random()
  return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
end

local function newJit(len)
  local j = gauss() * D.cpu.jitter + D.cpu.bias
  return math.max(-0.4 * len, math.min(0.4 * len, j))
end

function P.toggle()
  P.on = not P.on
  target, think, doneBeat, doneId = nil, 0, nil, nil
end

-- 行き先を決める。今の持ち場より十分に困っている所があるときだけ乗り換える
local function choose(s)
  local need = crew.needs(s)
  local best
  for _, id in ipairs(D.order) do
    if not best or need[id] > need[best] then best = id end
  end
  if not target or need[best] > need[target] * D.cpu.switchRatio + D.cpu.switchMargin then
    target = best
  end
end

-- 歩く向き dx と、梯子を上る/下りる
function P.intent(me, s, dt)
  think = think - dt
  if think <= 0 or not target then
    choose(s)
    think = D.cpu.rethink
  end
  local st = P.goal or D.stations[target] -- goal は持ち場でない行き先(客のそば)
  if me.climb ~= me.floor then return 0, false, false end
  if st.floor ~= me.floor then
    local d = W.ladderX - me.x
    if math.abs(d) <= W.ladderHalf * 0.5 then
      return 0, st.floor < me.floor, st.floor > me.floor
    end
    return d > 0 and 1 or -1, false, false
  end
  local d = st.x - me.x
  if math.abs(d) <= st.half * 0.3 then return 0, false, false end
  return d > 0 and 1 or -1, false, false
end

-- 持ち場で一押しする時刻なら、判定に渡す時計の値を返す
function P.hit(id)
  local len = music.beatLen(id) * D.stations[id].period
  local t = music.clock(id)
  local loop = music.loopLen(id)
  local x = (t - D.judge.latency) % loop
  local k = math.floor(x / len + 0.5) -- いちばん近い狙いの拍
  local d = x - k * len               -- その拍とのずれ
  local n = k % math.floor(loop / len + 0.5) -- ループの継ぎ目で同じ拍を2回数えない
  if doneId ~= id then
    -- 持ち場に着いた瞬間は、今の拍を済んだことにして次の拍から
    doneId, doneBeat, jit = id, n, newJit(len)
    return nil
  end
  if n ~= doneBeat and d >= jit then
    doneBeat, jit = n, newJit(len)
    if math.random() < D.cpu.skip then return nil end
    return t
  end
end

function P.leave() doneId = nil end

return P
