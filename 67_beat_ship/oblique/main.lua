-- 斜め上から見る版。歌・船の状態・船員の動きは親フォルダ(../)のコードをそのまま使う
package.path = love.filesystem.getSource() .. "/../?.lua;" .. package.path
local opt = { at = 0 }

function love.load(args)
  for i, a in ipairs(args) do
    if a == "--shot" then opt.shot = args[i + 1]
    elseif a == "--at" then opt.at = tonumber(args[i + 1]) or 0 end
  end
  local play = require("play")
  play.load(opt.shot ~= nil)
  if opt.shot then
    love.window.minimize()
    require("tools").shot(opt.shot, opt.at, play)
    love.event.quit()
    return
  end
  love.update, love.draw = play.update, play.draw
  love.mousepressed, love.mousereleased = play.mousepressed, play.mousereleased
  love.mousemoved = play.mousemoved
  love.keypressed = function(key, _, isRepeat) play.keypressed(key, isRepeat) end
end
