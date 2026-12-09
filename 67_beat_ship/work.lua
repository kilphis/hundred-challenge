-- 体の動き(マウス・キー)を「一押し」に変える。返すのは判定に使う時刻
local D = require("defs")
local music = require("music")
local K = {}
local W = D.work
local st = {}

function K.reset()
  st = { down = false, ang = nil, acc = 0, startY = 0, armed = false,
    dir = 0, ext = nil, extT = 0, lastKey = nil, taps = 0, tapT = 0 }
end
K.reset()

-- 持ち場に入る・出るたびに呼ぶ
function K.enter()
  local down = love.mouse.isDown(1)
  K.reset()
  st.down = down
end

function K.press(id, x, y, button)
  if id == "net" then -- 左右のクリックを交互に
    if st.lastKey == button then return end
    st.lastKey = button
    return music.clock(id)
  end
  if id == "stomp" then return music.clock(id) end -- クリックでも踏む
  st.down, st.armed, st.startY = true, true, y
  st.ang, st.acc = nil, 0
end

function K.release()
  st.down, st.ang, st.acc = false, nil, 0
end

-- (cx,cy) は巻き上げ機の中心。戻り値: 一押しの時刻 or nil
function K.move(id, x, y, cx, cy)
  if id == "capstan" and st.down then
    local dx, dy = x - cx, y - cy
    if dx * dx + dy * dy < W.capstanMinR ^ 2 then st.ang = nil return end
    local a = math.atan2(dy, dx)
    if st.ang then
      local d = (a - st.ang + math.pi) % (2 * math.pi) - math.pi
      st.acc = st.acc + d
    end
    st.ang = a
    if math.abs(st.acc) >= W.capstanStep then
      st.acc = st.acc - (st.acc > 0 and W.capstanStep or -W.capstanStep)
      return music.clock(id)
    end
  elseif id == "halyard" and st.down then
    if y < st.startY then st.startY, st.armed = y, true end
    if st.armed and y - st.startY >= W.haulPull then
      st.armed = false
      return music.clock(id)
    end
    -- 手を上に戻せば、押したままでもう一度引ける
    if not st.armed and y - st.startY < W.haulPull * 0.4 then st.armed = true end
  elseif id == "pump" then
    if not st.ext then st.ext, st.extT = y, music.clock(id) return end
    if st.dir == 0 then
      if math.abs(y - st.ext) > W.pumpBack then
        st.dir = y > st.ext and 1 or -1
        st.from, st.ext, st.extT = st.ext, y, music.clock(id)
      end
    elseif (y - st.ext) * st.dir > 0 then
      st.ext, st.extT = y, music.clock(id)       -- まだ同じ向き
    elseif (st.ext - y) * st.dir > W.pumpBack then -- 折り返した
      local swing = math.abs(st.ext - st.from)
      local t = st.extT
      st.from, st.dir, st.ext, st.extT = st.ext, -st.dir, y, music.clock(id)
      if swing >= W.pumpSwing then return t end
    end
  end
end

-- 操作パネル用: いまの自分の入力。p = 一押しまでの進み(0..1)
function K.view(id)
  local function clamp(v) return math.max(0, math.min(1, v)) end
  if id == "capstan" then
    return { down = st.down, p = clamp(math.abs(st.acc) / W.capstanStep),
      ang = st.ang, signed = st.acc / W.capstanStep, key = love.keyboard.isDown("space") }
  elseif id == "halyard" then
    local p = st.down and (st.armed and clamp((love.mouse.getY() - st.startY) / W.haulPull) or 1) or 0
    if not st.down and st.taps > 0 and love.timer.getTime() - st.tapT <= W.haulTapGap then
      p = st.taps / W.haulTaps -- キーの連打は、打つごとに 1/3 ずつ
    end
    return { down = st.down, p = p, key = love.keyboard.isDown("s", "down") }
  elseif id == "pump" then
    return { dir = st.dir, p = st.dir ~= 0 and clamp(math.abs(st.ext - st.from) / W.pumpSwing) or 0 }
  end
  if id == "net" then return { last = st.lastKey } end
  return { down = love.keyboard.isDown("space") or love.mouse.isDown(1) }
end

function K.key(id, key)
  if id == "net" and (key == "q" or key == "e") and st.lastKey ~= key then
    st.lastKey = key
    return music.clock(id)
  end
  if id == "stomp" and key == "space" then return music.clock(id) end
  -- キーボードだけでも: 巻き上げ機はスペースで¼周押す、帆の綱は S/↓ の3連打で手繰る(3打目を判定)
  if id == "capstan" and key == "space" then return music.clock(id) end
  if id == "halyard" and (key == "s" or key == "down") then
    local now = love.timer.getTime()
    if now - st.tapT > W.haulTapGap then st.taps = 0 end
    st.taps, st.tapT = st.taps + 1, now
    if st.taps >= W.haulTaps then
      st.taps = 0
      return music.clock(id)
    end
  end
  if id == "pump" and (key == "w" or key == "s" or key == "up" or key == "down") then
    local side = (key == "w" or key == "up") and "u" or "d"
    if st.lastKey ~= side then
      st.lastKey = side
      return music.clock(id)
    end
  end
end

return K
