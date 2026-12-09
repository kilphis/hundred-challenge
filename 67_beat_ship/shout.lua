-- 出港の掛け声と着港の歓声。音は tools/gen_shout.py が作る vocal/shout/*.wav(言葉と数値は defs の D.shout)
local D = require("defs")
local S = D.shout
local H = {}
local sources, duckT, duck = {}, 0, 1

local function load(name)
  local path = "vocal/shout/" .. name .. ".wav"
  if not love.filesystem.getInfo(path) then
    print(path .. " が無い。uv run tools/gen_shout.py で作る")
    return
  end
  local src = love.audio.newSource(path, "static")
  src:setVolume(S.volume)
  sources[name] = src
end

function H.init(silent)
  sources, duckT, duck = {}, 0, 1
  if silent then return end
  for id in pairs(S.lines) do load("depart_" .. id) end
  load("arrive")
end

-- 鳴らせたら true。鳴っている間は歌と太鼓を下げる
local function play(name, dur)
  local src = sources[name]
  if not src then return false end
  src:stop()
  src:play()
  duckT = dur
  return true
end

function H.depart(id) return play("depart_" .. id, S.answerAt + S.answerDur) end
function H.arrive() return play("arrive", S.cheerDur - 1) end

-- 歌と太鼓に掛ける倍率
function H.update(dt)
  duckT = math.max(0, duckT - dt)
  duck = duck + ((duckT > 0 and S.duck or 1) - duck) * math.min(1, dt * 6)
  return duck
end

return H
