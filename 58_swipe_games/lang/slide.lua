-- Lua: でこぼこ道。進みやすい所と、進みにくい所が交互に来る
local x = 0
while true do
  local finger, down, dt = io.read("n", "n", "n")
  if not dt then break end
  if down == 1 then
    x = finger + 0.05 * math.sin(6 * math.pi * finger)
  else
    x = x - x * math.min(1, 12 * dt)
  end
  if down == 2 then x = 0 end
  io.write(string.format("%.5f\n", x))
  io.flush()
end
