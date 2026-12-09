function love.conf(t)
  local shot = false
  for _, a in ipairs(arg or {}) do
    if a == "--shot" then shot = true end
  end
  t.identity = "day67_ship_oblique"
  t.version = "11.5"
  t.window.title = "拍で働く船(斜め上)"
  t.window.width, t.window.height = 1280, 720
  t.window.msaa = 4
  t.window.highdpi = true
  t.modules.joystick = false
  t.modules.physics = false
  t.modules.video = false
  if shot then
    t.window.width, t.window.height = 64, 64
    t.window.x, t.window.y = -4000, -4000
    t.window.borderless = true
    t.window.highdpi = false
    t.modules.audio = false
  end
end
