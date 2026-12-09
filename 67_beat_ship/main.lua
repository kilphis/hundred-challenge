local opt = { at = 0 }

-- --route の値(番号 / goal の名前 / 行き先か理由の言葉)を routes の番号にする
local function findRoute(v)
  local routes = require("defs").voyage.routes
  local n = tonumber(v)
  if n then return routes[n] and n end
  if not v or v == "" then return nil end
  for i, r in ipairs(routes) do
    if r.goal == v or r.to:find(v, 1, true) or r.why:find(v, 1, true) then return i end
  end
end

local function listRoutes()
  print("--route に指定できる航海(番号か名前):")
  for i, r in ipairs(require("defs").voyage.routes) do
    print(("  %d  %-8s %s へ — %s"):format(i, r.goal or "-", r.to, r.why))
  end
end

function love.load(args)
  for i, a in ipairs(args) do
    if a == "--check" then opt.check = true
    elseif a == "--audiotest" then opt.audiotest = true
    elseif a == "--shot" then opt.shot = args[i + 1]
    elseif a == "--hit" then opt.hit = args[i + 1]
    elseif a == "--cpu" then opt.cpu = true
    elseif a == "--route" then
      local n = findRoute(args[i + 1])
      if not n then
        listRoutes()
        love.event.quit()
        return
      end
      require("defs").voyage.start = n
    elseif a == "--streak" then opt.streak = tonumber(args[i + 1])
    elseif a == "--at" then opt.at = tonumber(args[i + 1]) or 0 end
  end
  if opt.audiotest then
    require("tools").audiotest()
    love.event.quit()
    return
  end
  if opt.check then
    require("tools").check()
    love.event.quit()
    return
  end
  local game = require("game")
  game.load(opt.shot ~= nil)
  if opt.cpu then require("cpu").on = true end
  if opt.streak then require("grow").demo = { id = opt.hit, n = opt.streak } end
  if opt.shot then
    love.window.minimize()
    -- 撮影中のエラーは文字で出して終わる(エラー画面のまま止まらない)
    local ok, err = xpcall(require("tools").shot, debug.traceback, opt.shot, opt.at, game, opt.hit)
    if not ok then print(err) end
    love.event.quit()
    return
  end
  -- 文字入力は使わないので切る(日本語入力のままでも変換候補が出ないように)
  love.keyboard.setTextInput(false)
  local music, ui = require("music"), require("draw_ui")
  love.update = game.update
  love.draw = function()
    game.draw()
    love.graphics.origin()
    ui.vocalTag(music.vocalLabel())
    local verse = music.verseLabel()
    if verse then ui.verseTag(verse) end
  end
  love.mousepressed, love.mousereleased = game.mousepressed, game.mousereleased
  love.mousemoved = game.mousemoved
  love.keypressed = function(key, _, isRepeat)
    if key == "v" and not isRepeat then music.nextSinger() end
    if key == "l" and not isRepeat then music.nextLyrics() end
    game.keypressed(key, isRepeat)
  end
end
