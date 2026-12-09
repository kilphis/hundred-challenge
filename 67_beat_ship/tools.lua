-- --check と --shot
local D = require("defs")
local T = {}

-- 全体のうち 200Hz より下の力の割合(重さの目安)
local function lowRatio(b)
  local a = 1 - math.exp(-2 * math.pi * 200 / D.sampleRate)
  local lp, low, all = 0, 0, 0
  for i = 0, b.n - 1 do
    lp = lp + a * (b.d[i] - lp)
    low, all = low + lp * lp, all + b.d[i] * b.d[i]
  end
  return low / all
end

function T.check()
  local synth, music = require("synth"), require("music")
  local t0 = love.timer.getTime()
  for _, id in ipairs(D.order) do
    local r = synth.station(id)
    print(("%-8s %2d拍 %6.2fs  最大振幅(合成時) 太鼓%.2f 音頭%.2f 応え%.2f"):format(
      id, r.beats, r.length, r.peaks[1], r.peaks[2], r.peaks[3]))
  end
  print(("合成 %.2f 秒"):format(love.timer.getTime() - t0))
  print(("足踏み: 200Hz より下の割合 %.0f%%"):format(lowRatio(synth.stomp()) * 100))
  for _, g in ipairs({ "perfect", "good", "off" }) do
    local h = synth.hit(g)
    print(("打撃音 %-8s %.2fs  最大振幅(合成時) %.2f"):format(g, h.n / D.sampleRate, synth.peak(h)))
  end
  for i, h in ipairs(synth.heys()) do
    print(("掛け声%d %.2fs"):format(i, h.sd:getDuration()))
  end
  local made = 0
  for _, v in ipairs(D.vocal.verses) do
    if not v.kana or love.filesystem.getInfo("vocal/en/verses/" .. v.id .. "_crowd.wav") then made = made + 1 end
  end
  print(("替え詞 %d 行のうち歌声あり %d(無い詞は飛ばして歌う。作る: uv run tools/gen_vocal.py verses)"):format(#D.vocal.verses, made))
  local fails = 0
  local function expect(label, got, want)
    if got ~= want then fails = fails + 1; print("NG", label, got, want) end
  end
  expect("ぴったり", music.grade(0), "perfect")
  expect("早め0.05", music.grade(-0.05), "perfect")
  expect("遅れ0.10", music.grade(0.10), "good")
  expect("ずれ0.30", music.grade(0.30), "off")
  local d, i = music.offset(1.95, 1.0)
  expect("次の拍", i, 2)
  expect("早い向き", d < 0, true)
  print(fails == 0 and "判定テスト OK" or ("判定テスト NG " .. fails))
end

-- --audiotest: 音量0で実際に鳴らし、踏み鳴らしの替え詞が切り替わるかを見る(拍を飛ばして試す)
function T.audiotest()
  local music = require("music")
  music.init(false)
  love.audio.setVolume(0)
  local fails = 0
  local function at(b) music.seekBeat("stomp", b); music.update(1 / 60, "stomp", {}) end
  local function expect(label, ok) if not ok then fails = fails + 1 end print((ok and "OK " or "NG ") .. label) end
  at(1); local first = music.verseLabel()
  expect("最初の周は sailor: " .. tostring(first), first and first:find("sailor") ~= nil)
  at(19.9); at(20.1)
  at(31.9); at(0.5); local early = music.verseLabel()
  expect("次の周の頭で音頭取りの詞が替わる: " .. tostring(early), early ~= first)
  at(3.9); at(4.1)
  at(16.5); expect("応えも同じ詞になる: " .. tostring(music.verseLabel()), music.verseLabel() == early)
  print(fails == 0 and "替え詞テスト OK" or ("替え詞テスト NG " .. fails))
end

-- seconds ぶん自動の船員だけで進めて、Canvas に描いて PNG にする
function T.shot(path, seconds, game, hit)
  local stage = 1
  for i = 1, math.floor(seconds * 30) do
    game.update(1 / 30) -- --cpu なら「あなた」も働く
    local s = game.state()
    if s.stage ~= stage then
      stage = s.stage
      print(("%6.1fs %s"):format(i / 30, D.stages[stage].name))
    end
  end
  if hit then
    game.demoHit(hit)
    for _ = 1, 9 do game.step(1 / 60) end -- 叩いて約0.15秒後
  end
  local canvas = love.graphics.newCanvas(1280, 720, { msaa = 4, dpiscale = 1 })
  love.graphics.setCanvas({ canvas, stencil = true })
  game.draw()
  love.graphics.setCanvas()
  local png = canvas:newImageData():encode("png"):getString()
  local f = assert(io.open(path, "wb"))
  f:write(png)
  f:close()
  print("saved " .. path)
end

return T
