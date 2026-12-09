function love.conf(t)
  local check, shot, audio = false, false, false
  for _, a in ipairs(arg or {}) do
    if a == "--check" then check = true elseif a == "--shot" then shot = true
    elseif a == "--audiotest" then check, audio = true, true end
  end
  t.identity = "day67_ship"
  t.version = "11.5"
  t.window.title = "拍で働く船"
  t.window.width, t.window.height = 1280, 720
  t.window.msaa = 4
  t.window.highdpi = true
  t.modules.joystick = false
  t.modules.physics = false
  t.modules.video = false
  if check then
    t.window = false
    t.modules.window = false
    t.modules.graphics = false
    t.modules.audio = audio -- --audiotest は音を鳴らす(音量0)
  elseif shot then
    -- 画面の外に小さく作る(絵は Canvas に描くので大きさは関係ない)
    t.window.width, t.window.height = 64, 64
    t.window.x, t.window.y = -4000, -4000
    t.window.borderless = true
    t.window.highdpi = false
    t.modules.audio = false
  end
end
