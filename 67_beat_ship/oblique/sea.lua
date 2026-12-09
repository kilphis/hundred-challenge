-- 空と海(斜め上)
local V = require("view")
local E = {}
local lg, sin = love.graphics, math.sin
local grad

local function vgrad(y0, y1, a, b)
  grad = grad or lg.newMesh(4, "fan", "stream")
  grad:setVertices({
    { 0, y0, 0, 0, a[1], a[2], a[3], 1 }, { 1280, y0, 0, 0, a[1], a[2], a[3], 1 },
    { 1280, y1, 0, 0, b[1], b[2], b[3], 1 }, { 0, y1, 0, 0, b[1], b[2], b[3], 1 } })
  lg.setColor(1, 1, 1)
  lg.draw(grad)
end

local function horizon() return math.max(60, 300 - V.pitch * 5) end

function E.back(s)
  local c, hz = s.cur, horizon()
  vgrad(0, hz, c.top, c.bottom)
  lg.setColor(1, 0.92, 0.65, (1 - c.rain) * 0.95)
  lg.circle("fill", 1130, math.min(70, hz - 20), 26)
  local shade = 0.95 - c.rain * 0.72
  for i = 1, 7 do
    local x = (i * 233 - s.t * (8 + c.wind * 40) * (1 + i % 3 * 0.3)) % 1600 - 160
    local y = 20 + (i * 71) % math.max(40, hz - 30)
    lg.setColor(shade, shade, shade + 0.04, 0.35 + c.rain * 0.4)
    lg.ellipse("fill", x, y, 70 + c.rain * 60, 13 + c.rain * 10)
    lg.ellipse("fill", x + 35, y - 8, 42 + c.rain * 30, 13 + c.rain * 8)
  end
  local m = c.sea
  vgrad(hz, 720, { m[1] * 1.5, m[2] * 1.4, m[3] * 1.3 }, { m[1] * 0.85, m[2] * 0.85, m[3] * 0.85 })
  if s.flash > 0.5 and s.boltX then
    lg.setColor(0.95, 0.97, 1, s.flash)
    lg.setLineWidth(3)
    local x = s.boltX
    lg.line(x, 0, x - 14, hz * 0.4, x + 8, hz * 0.45, x - 18, hz)
  end
  -- 海面の波。船が進むと後ろへ流れる
  lg.setLineWidth(2)
  local amp = 5 + s.cur.roll * 180
  local flow = (s.dist * 160 + s.t * 12) % 190
  for i = -6, 15 do
    for j = -9, 9 do
      local x = i * 190 - flow + (j % 2) * 95
      local z = j * 105 + ((i * 37) % 5) * 9
      local bob = sin(s.t * 1.6 + i * 1.7 + j) * amp
      local ax, ay = V.p(x - 22, V.waterH + bob, z)
      local mx, my = V.p(x, V.waterH + bob + 6, z)
      local bx, by = V.p(x + 22, V.waterH + bob, z)
      if my > hz + 6 then
        lg.setColor(0.85, 0.93, 1, 0.1 + s.cur.rain * 0.08)
        lg.line(ax, ay, mx, my, bx, by)
      end
    end
  end
  lg.setLineWidth(1)
end

-- 船底を沈めて見せる水の帯。outline は船の手前の舷の {x,z} の並び(船尾→舳先)
function E.front(s, outline)
  local pts = {}
  local a = 3 + s.cur.roll * 120
  for i = 1, #outline - 1 do
    local p, q = outline[i], outline[i + 1]
    for k = 0, 3 do
      local x = p[1] + (q[1] - p[1]) * k / 4
      local z = p[2] + (q[2] - p[2]) * k / 4
      local sx, sy = V.p(x, V.waterH + sin(x / 55 + s.t * 2 + s.dist * 4) * a, z)
      pts[#pts + 1] = { sx, sy }
    end
  end
  local m = s.cur.sea
  lg.setColor(m[1] * 0.95, m[2] * 0.95, m[3] * 0.95, 0.88)
  for i = 1, #pts - 1 do
    local p, q = pts[i], pts[i + 1]
    local d = 30 * V.k
    lg.polygon("fill", p[1], p[2], q[1], q[2], q[1], q[2] + d, p[1], p[2] + d)
  end
  lg.setColor(0.9, 0.96, 1, 0.35 + s.speed * 0.5)
  lg.setLineWidth(2 + s.speed * 4)
  for i = 1, #pts - 1 do lg.line(pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2]) end
  lg.setLineWidth(1)
end

return E
