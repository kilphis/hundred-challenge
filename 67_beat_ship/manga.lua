-- 掛け声のマンガ文字: 「ハイッ!」「セイッ!」が画面にドンと出て、揺れて消える。数値と言葉は defs の D.manga
local D = require("defs")
local M = {}
local lg = love.graphics
local X = D.manga
local font
local list, last = {}, nil

function M.load()
  -- 主書体は X.font(fonts/ 内のファイル)。無い字は、ヒラギノ W9 で補う
  local sub
  local fh = io.open("/System/Library/Fonts/ヒラギノ角ゴシック W9.ttc", "rb")
  if fh then
    sub = lg.newFont(love.filesystem.newFileData(fh:read("*a"), "manga.ttc"), X.size)
    fh:close()
  end
  local ok, f = pcall(lg.newFont, X.font, X.size)
  font = ok and f or sub or lg.newFont(X.size)
  if font ~= sub and sub then font:setFallbacks(sub) end
end

function M.reset() list, last = {}, nil end

local function rnd(a, b) return a + math.random() * (b - a) end

-- 言葉を1つ、直前と違うものから選んで出す
function M.pop(word) -- word を渡すとその言葉(集まる仕事の「セー」「ノッ!」)
  local i = math.random(#X.words)
  if i == last then i = i % #X.words + 1 end
  if word then i = nil else last = i end
  if #list >= X.max then table.remove(list, 1) end
  list[#list + 1] = {
    text = word or X.words[i], t = 0, rot = rnd(-X.tilt, X.tilt),
    x = rnd(X.area[1], X.area[3]), y = rnd(X.area[2], X.area[4]),
    scale = rnd(0.85, 1.15),
  }
end

function M.update(dt)
  for i = #list, 1, -1 do
    list[i].t = list[i].t + dt
    if list[i].t > X.life then table.remove(list, i) end
  end
end

-- 集中線: 文字の後ろに放射状の細い三角
local function burst(m, k, alpha)
  local n, r0, r1 = X.rays, X.size * 0.9, X.size * (1.6 + k * 0.6)
  lg.setColor(1, 0.95, 0.6, alpha * 0.55)
  for j = 0, n - 1 do
    local a = j / n * 6.2832 + m.rot * 3
    local w = 0.05 + 0.04 * ((j * 7) % 3)
    lg.polygon("fill", math.cos(a - w) * r0, math.sin(a - w) * r0 * 0.6,
      math.cos(a) * r1, math.sin(a) * r1 * 0.6, math.cos(a + w) * r0, math.sin(a + w) * r0 * 0.6)
  end
end

local RING = {}
for j = 0, 15 do RING[#RING + 1] = { math.cos(j / 16 * 6.2832), math.sin(j / 16 * 6.2832) } end

function M.draw()
  if not font then return end
  lg.setFont(font)
  for _, m in ipairs(list) do
    local p = m.t / X.life
    local alpha = p > 0.7 and 1 - (p - 0.7) / 0.3 or 1
    -- 出だしは大きくドンと出て縮み(オーバーシュート)、そのあと細かく震える
    local pop = m.t < X.popTime and 1 + X.popBoost * (1 - m.t / X.popTime) ^ 2 or 1
    local shake = m.t > X.popTime and math.sin(m.t * 60) * X.shake * (1 - p) or 0
    local w = font:getWidth(m.text)
    lg.push()
    lg.translate(m.x + shake, m.y)
    lg.rotate(m.rot)
    lg.scale(m.scale * pop)
    burst(m, p, alpha)
    -- 白いふち → 黒いふち → 黄色い文字
    local function ring(r, cr, cg, cb)
      lg.setColor(cr, cg, cb, alpha)
      for _, d in ipairs(RING) do lg.print(m.text, -w / 2 + d[1] * r, -X.size / 2 + d[2] * r) end
    end
    ring(X.outline + X.edge, 1, 1, 1)
    ring(X.outline, 0.08, 0.05, 0.05)
    lg.setColor(1, 0.86, 0.15, alpha)
    lg.print(m.text, -w / 2, -X.size / 2)
    lg.pop()
  end
  lg.setColor(1, 1, 1)
end

return M
