-- day48: 筆の清書(筆A: 入り・抜き。太さ = 筆圧 × 速さ)
-- できること: 描く / 取り消し(Z・⌘Z) / 保存(S・⌘S)。それだけ。

local W0   = 14    -- 筆の基本の太さ
local VMAX = 2.0   -- 速さ(px/ms)の上限の目安
local PAPER = {0.973, 0.957, 0.918}
local INK   = {0.106, 0.102, 0.094}

local strokes = {}   -- 確定した線(準備済みの点列)
local raw = nil      -- 描いている最中の生の点
local canvas         -- 確定した線を描き込んだ紙
local font
local msg, msgT = "", -10

local btns = {
  {key = "undo", label = "取り消し  Z", x = 16,  y = 16, w = 130, h = 32},
  {key = "save", label = "保存  S",     x = 156, y = 16, w = 100, h = 32},
}

local function clamp(x, a, b) return math.max(a, math.min(b, x)) end
local function smooth(a, b, x)
  local t = clamp((x - a) / (b - a), 0, 1)
  return t * t * (3 - 2 * t)
end
local function now() return love.timer.getTime() * 1000 end

-- 弧長 1px 刻みに並べ直す(時刻も補間)
local function resample(pts)
  local out = {{x = pts[1].x, y = pts[1].y, t = pts[1].t}}
  local acc = 0
  for i = 2, #pts do
    local a, b = pts[i - 1], pts[i]
    local d = math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2)
    if d > 0 then
      local s = 1 - acc
      while s <= d do
        local r = s / d
        out[#out + 1] = {x = a.x + (b.x - a.x) * r, y = a.y + (b.y - a.y) * r,
                         t = a.t + (b.t - a.t) * r}
        s = s + 1
      end
      acc = d - (s - 1)
    end
  end
  return out
end

local function pressure(u, harai)
  local p = 0.4 + 0.6 * smooth(0, 0.07, u)              -- 入り
  if harai then p = p * (1 - 0.95 * smooth(0.6, 1, u))  -- 払い
  else          p = p * (1 + 0.15 * smooth(0.9, 1, u))  -- 止め
  end
  return p
end

-- 生の点 → 太さつきの点列。final=false の間(描いている最中)は止め扱い
local function prepare(r, final)
  local n0 = #r
  local sm = {}
  for i = 1, n0 do
    local a, c = r[math.max(1, i - 1)], r[math.min(n0, i + 1)]
    sm[i] = {x = (a.x + r[i].x + c.x) / 3, y = (a.y + r[i].y + c.y) / 3, t = r[i].t}
  end
  local P = resample(sm)
  local n = #P
  for i = 1, n do
    local lo, hi = math.max(1, i - 6), math.min(n, i + 6)
    local dt = math.max(1, P[hi].t - P[lo].t)
    P[i].v = clamp((hi - lo) / dt, 0, VMAX * 1.5)
  end
  local harai = false
  if final then
    local from = math.floor(n * 0.85) + 1
    local sum, cnt = 0, 0
    for i = from, n do sum = sum + P[i].v; cnt = cnt + 1 end
    harai = cnt > 0 and (sum / cnt) > 0.7
  end
  for i = 1, n do
    local u = n > 1 and (i - 1) / (n - 1) or 0
    P[i].w = W0 * pressure(u, harai) * (1 - 0.45 * clamp(P[i].v / VMAX, 0, 1))
  end
  return P
end

local function drawStroke(P)
  love.graphics.setColor(INK)
  for _, p in ipairs(P) do
    love.graphics.circle("fill", p.x, p.y, math.max(0.3, p.w / 2), 24)
  end
end

local function rebuild()
  love.graphics.setCanvas(canvas)
  love.graphics.clear(PAPER)
  for _, P in ipairs(strokes) do drawStroke(P) end
  love.graphics.setCanvas()
end

local function undo()
  if raw then return end
  if #strokes == 0 then msg, msgT = "取り消すものがありません", love.timer.getTime(); return end
  table.remove(strokes)
  rebuild()
  msg, msgT = "1画もどしました", love.timer.getTime()
end

local function save()
  if raw then return end
  local name = os.date("brush_%Y%m%d_%H%M%S") .. ".png"
  local data = canvas:newImageData():encode("png")
  local bytes = data:getString()
  -- まず love . で開いたフォルダの saves/ に。だめなら LÖVE の保存先に。
  local src = love.filesystem.getSource()
  local path
  if love.filesystem.isFused() == false then
    os.execute('mkdir -p "' .. src .. '/saves"')
    local f = io.open(src .. "/saves/" .. name, "wb")
    if f then f:write(bytes); f:close(); path = src .. "/saves/" .. name end
  end
  if not path then
    love.filesystem.write(name, bytes)
    path = love.filesystem.getSaveDirectory() .. "/" .. name
  end
  msg, msgT = "保存しました: " .. path, love.timer.getTime()
end

local function hitButton(x, y)
  for _, b in ipairs(btns) do
    if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then return b end
  end
end

function love.load()
  love.graphics.setLineStyle("smooth")
  -- love.filesystem はフォルダ外を読めないので、io.open で読んで渡す
  font = nil
  for _, path in ipairs({
    "/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc",
    "/System/Library/Fonts/Hiragino Sans GB.ttc",
  }) do
    local fh = io.open(path, "rb")
    if fh then
      local bytes = fh:read("*a"); fh:close()
      local ok, f = pcall(love.graphics.newFont, love.filesystem.newFileData(bytes, "jp.ttc"), 14)
      if ok then font = f; break end
    end
  end
  font = font or love.graphics.newFont(14)
  love.graphics.setFont(font)
  local w, h = love.graphics.getDimensions()
  canvas = love.graphics.newCanvas(w, h, {msaa = 4})
  rebuild()
end

function love.mousepressed(x, y, button)
  if button ~= 1 then return end
  local b = hitButton(x, y)
  if b then
    if b.key == "undo" then undo() else save() end
    return
  end
  raw = {{x = x, y = y, t = now()}}
end

function love.mousemoved(x, y)
  if raw then raw[#raw + 1] = {x = x, y = y, t = now()} end
end

function love.mousereleased(x, y, button)
  if button ~= 1 or not raw then return end
  raw[#raw + 1] = {x = x, y = y, t = now()}
  local P = prepare(raw, true)
  raw = nil
  strokes[#strokes + 1] = P
  love.graphics.setCanvas(canvas)
  drawStroke(P)
  love.graphics.setCanvas()
end

function love.keypressed(key)
  if key == "z" then undo()
  elseif key == "s" then save()
  elseif key == "escape" then love.event.quit() end
end

function love.draw()
  love.graphics.setColor(1, 1, 1)
  love.graphics.draw(canvas, 0, 0)
  if raw then drawStroke(prepare(raw, false)) end

  -- ボタン(紙には写らない)
  local mx, my = love.mouse.getPosition()
  local over = hitButton(mx, my)
  for _, b in ipairs(btns) do
    love.graphics.setColor(1, 1, 1, over == b and 0.95 or 0.7)
    love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, 6, 6)
    love.graphics.setColor(0.42, 0.40, 0.35)
    love.graphics.rectangle("line", b.x, b.y, b.w, b.h, 6, 6)
    love.graphics.setColor(INK)
    love.graphics.printf(b.label, b.x, b.y + 8, b.w, "center")
  end

  local age = love.timer.getTime() - msgT
  if age < 3 then
    love.graphics.setColor(0.42, 0.40, 0.35, clamp(3 - age, 0, 1))
    love.graphics.print(msg, 16, 58)
  end
end

-- 確認用: love . --test で、線を2本引いて1本取り消し、保存して終わる
local _load = love.load
function love.load(args)
  _load()
  if args and args[1] == "--test" then
    local function line(pts, dt)
      local t = 0
      raw = {}
      for _, p in ipairs(pts) do raw[#raw + 1] = {x = p[1], y = p[2], t = t}; t = t + dt end
      local P = prepare(raw, true); raw = nil
      strokes[#strokes + 1] = P
    end
    local a = {}
    for i = 0, 40 do a[#a + 1] = {100 + i * 15, 200 + math.sin(i / 5) * 40} end
    line(a, 6)    -- ゆっくり(止め)
    local b = {}
    for i = 0, 40 do b[#b + 1] = {100 + i * 15, 400 + math.sin(i / 5) * 40} end
    line(b, 1.5)  -- 速い(払い)
    local c = {{100, 550}, {800, 550}}
    line(c, 5)
    undo()        -- c を取り消す
    save()
    print(msg, "strokes=" .. #strokes)
    love.event.quit()
  end
end
