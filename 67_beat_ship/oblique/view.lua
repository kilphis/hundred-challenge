-- カメラ(斜めの投影)と、この版だけの配置の数値
-- 世界座標: x = 船の長さ方向(横版の x と同じ)、h = 甲板からの高さ、z = 幅方向(+ が手前)
local V = {}
local rad, sin, cos = math.rad, math.sin, math.cos

V.home = { yaw = 32, pitch = 28 }            -- 最初の向き(度)
V.limit = { yaw = { -45, 45 }, pitch = { 0, 50 } }
V.dragSpeed = 0.25                           -- 右ドラッグ 1px で何度回るか
V.k, V.ox, V.oy, V.cx = 0.92, 640, 395, 660  -- 拡大率、画面の中心、船の中心の x
V.waterH = -165

V.stationZ = { capstan = 0, halyard = 50, stomp = 30, pump = 55 }
V.ladderZ = 70
V.walkZ = 45

V.yaw, V.pitch = V.home.yaw, V.home.pitch
local sy, cy, sp, cp
local function update()
  sy, cy = sin(rad(V.yaw)), cos(rad(V.yaw))
  sp, cp = sin(rad(V.pitch)), cos(rad(V.pitch))
end
update()

local function clamp(v, r) return math.max(r[1], math.min(r[2], v)) end
function V.turn(dx, dy)
  V.yaw = clamp(V.yaw + dx * V.dragSpeed, V.limit.yaw)
  V.pitch = clamp(V.pitch + dy * V.dragSpeed, V.limit.pitch)
  update()
end
function V.reset()
  V.yaw, V.pitch = V.home.yaw, V.home.pitch
  update()
end

function V.p(x, h, z)
  local rx = x - V.cx
  return V.ox + (rx * cy - z * sy) * V.k, V.oy + (-h * cp + (rx * sy + z * cy) * sp) * V.k
end
-- 大きいほど手前
function V.depth(x, z) return (x - V.cx) * sy + z * cy end
-- 地面に置いた円のつぶれ具合
function V.flat() return math.max(0.12, sp) end

-- {x,h,z} の並びを塗る/線にする
function V.poly(mode, pts)
  local out = {}
  for _, q in ipairs(pts) do
    local a, b = V.p(q[1], q[2], q[3])
    out[#out + 1], out[#out + 2] = a, b
  end
  if mode == "path" then love.graphics.line(out) else love.graphics.polygon(mode, out) end
end

return V
