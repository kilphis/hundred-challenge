-- ループの再生・音量・拍の時計・判定
local D = require("defs")
local shout = require("shout")
local manga = require("manga")
local M = {}
local tracks, silent, simT = {}, false, 0
local heys, lastHey = {}, nil
local vocalOn = true
local setIndex, singer = 1, 1
for i, s in ipairs(D.vocal.sets) do if s.id == D.vocal.set then setIndex = i end end
for i, n in ipairs(D.vocal.candidates) do if n == D.vocal.caller then singer = i end end

-- VOICEVOX で作った声。無い・長さが合わない(節やテンポを変えた)ときは nil = 合成の声のまま
local function vocal(file, samples)
  local path = "vocal/" .. D.vocal.sets[setIndex].id .. "/" .. file .. ".wav"
  if not love.filesystem.getInfo(path) then return nil end
  local sd = love.sound.newSoundData(path)
  if math.abs(sd:getSampleCount() - samples) > 1 then
    print(path .. " の長さが合わない。uv run tools/gen_vocal.py で作り直す")
    return nil
  end
  return sd
end

-- 踏み鳴らしの替え詞(英語のときだけ)。音頭取りと応えは別々の時に切り替える(下の stepVerse)
local verse = { caller = 1, crowd = 1, heard = 1, round = 1 }
local function versesOn(id) return id == "stomp" and vocalOn and D.vocal.sets[setIndex].id == "en" end

local function verseFile(i, who)
  local v = D.vocal.verses[i]
  if who == "crowd" then return v.kana and ("verses/" .. v.id .. "_crowd") or "crowd_stomp" end
  return v.kana and ("verses/" .. v.id .. "_" .. who) or (who .. "_stomp")
end

local function vocalFiles(id)
  local name = D.vocal.candidates[singer]
  if versesOn(id) then return { vcaller = verseFile(verse.caller, name), vcrowd = verseFile(verse.crowd, "crowd") } end
  return { vcaller = name .. "_" .. id, vcrowd = "crowd_" .. id }
end

-- いまの歌詞と歌手の声に差し替える。太鼓の位置に合わせて鳴らすので拍はずれない
local function loadVocal()
  local fresh = {}
  for id, tr in pairs(tracks) do
    if tr.src then
      for k, file in pairs(vocalFiles(id)) do
        if tr.src[k] then tr.src[k]:stop() tr.src[k] = nil end
        local sd = vocal(file, tr.samples)
        if sd then
          local s = love.audio.newSource(sd)
          s:setLooping(true)
          s:setVolume(0)
          tr.src[k] = s
          fresh[#fresh + 1] = { s, tr.src.drum }
        end
      end
    end
  end
  for _, p in ipairs(fresh) do p[1]:seek(p[2]:tell("samples"), "samples") end
  for _, p in ipairs(fresh) do p[1]:play() end
end

function M.nextLyrics()
  setIndex = setIndex % #D.vocal.sets + 1
  vocalOn = true
  loadVocal()
end

-- 4人 → 合成の声 → また1人目
function M.nextSinger()
  if not vocalOn then vocalOn, singer = true, 1
  elseif singer == #D.vocal.candidates then vocalOn = false
  else singer = singer + 1 end
  if vocalOn then loadVocal() end
end

function M.lyricsId() return D.vocal.sets[setIndex].id end

-- 1本だけ差し替える。無音の所で替えるので、頭が欠けても聞こえない
local function swap(tr, k, file)
  local sd = vocal(file, tr.samples)
  if not sd then return false end
  local s = love.audio.newSource(sd)
  s:setLooping(true)
  s:setVolume(0)
  if tr.src[k] then tr.src[k]:stop() end
  tr.src[k] = s
  s:seek(tr.src.drum:tell("samples"), "samples")
  s:play()
  return true
end

local function crossed(a, b, at) -- ループ内の拍 a → b の間に at を通ったか(一周の折り返しも見る)
  if a <= b then return a < at and at <= b end
  return at > a or at <= b
end

-- 音頭取りが歌い終えて大勢が応えている間(後半の1/4)に、次の周の音頭取りを選んで替える。
-- 次の周の頭の子音(弱起)はループの最後に入っているので、ここで替えておけば間に合う。
-- 大勢の声は、音頭取りが歌っている前半の1/4で追いつく(そこは大勢が黙っている)
local function stepVerse(tr)
  if not versesOn("stomp") or not tr.src.vcaller then return end
  local half = tr.length / tr.beat / 2
  local b = tr.src.drum:tell("seconds") / tr.beat
  local prev = tr.verseBeat or b
  tr.verseBeat = b
  local Vs = D.vocal.verses
  if crossed(prev, b, half * 1.25) then
    for _ = 1, 4 do -- 作っていない詞は飛ばす
      local i = love.math.random(#Vs - 1)
      if i >= verse.caller then i = i + 1 end
      if swap(tr, "vcaller", verseFile(i, D.vocal.candidates[singer])) then
        verse.caller, verse.round = i, verse.round + 1
        print(("[歌] %d周目の詞 → %s (拍 %.2f で替えた)"):format(verse.round, Vs[i].id, b))
        break
      end
    end
  elseif crossed(prev, b, half * 0.25) and verse.crowd ~= verse.caller then
    if swap(tr, "vcrowd", verseFile(verse.caller, "crowd")) then verse.crowd = verse.caller end
  end
  verse.heard = b < half and verse.caller or verse.crowd
end

-- 確かめ用(--audiotest): 持ち場の全部の音を拍 b の位置へ送る
function M.seekBeat(id, b)
  local tr = tracks[id]
  for _, s in pairs(tr.src) do s:seek(b * tr.beat) end
end

-- いま聞こえている替え詞(英語のときだけ)
function M.verseLabel()
  if not versesOn("stomp") then return nil end
  return "♪ " .. D.vocal.verses[verse.heard].text
end

function M.vocalLabel()
  if not vocalOn then return "歌: 合成の声   [L] 歌詞  [V] 声" end
  return "歌: " .. D.vocal.sets[setIndex].label .. " / VOICEVOX:" .. D.vocal.candidates[singer] .. "   [L] 歌詞  [V] 声"
end

local hits = {}

-- 時刻 t にいちばん近い狙いの拍とのずれ(秒)と、その拍の番号
function M.offset(t, period)
  local i = math.floor(t / period + 0.5)
  return t - i * period, i
end

function M.grade(d)
  local J, a = D.judge, math.abs(d)
  if a <= J.perfect then return "perfect" elseif a <= J.good then return "good" end
  return "off"
end

function M.init(isSilent)
  shout.init(isSilent)
  silent = isSilent
  local synth = not silent and require("synth")
  local all = {}
  for _, id in ipairs(D.order) do
    local st = D.stations[id]
    local tr = { streak = 0, last = nil, lastAt = 0, beat = 60 / st.bpm, vol = D.volume.far, crowdVol = 0 }
    local beats = 0
    for _, n in ipairs(D.songs[id]) do beats = beats + n[2] end
    tr.length = beats * 2 * tr.beat
    if not silent then
      local r = synth.station(id)
      tr.length = r.length
      tr.src = {}
      tr.samples = r.drum:getSampleCount()
      for _, k in ipairs({ "drum", "caller", "crowd" }) do
       if r[k] then
        local s = love.audio.newSource(r[k])
        s:setLooping(true)
        s:setVolume(0)
        tr.src[k] = s
        all[#all + 1] = s
       end
      end
    end
    tracks[id] = tr
  end
  if not silent then
    for _, h in ipairs(synth.heys()) do
      local src = love.audio.newSource(h.sd)
      src:setVolume(D.volume.hey * h.gain)
      heys[#heys + 1] = src
    end
    for _, g in ipairs({ "perfect", "good", "off" }) do
      hits[g] = love.audio.newSource(synth.toSoundData(synth.hit(g), 0.95))
      hits[g]:setVolume(D.volume.hit[g])
    end
    love.audio.setVolume(D.volume.master)
    love.audio.play(all) -- 同時に再生開始
    loadVocal()
  end
end

-- ループ内の再生位置(秒)。判定はこれだけを使う
function M.clock(id)
  local tr = tracks[id]
  if silent then return simT % tr.length end
  return tr.src.drum:tell("seconds")
end

-- 聞こえている拍の番号と、その中の位置 0..1
function M.beatPhase(id)
  local tr = tracks[id]
  local t = (M.clock(id) - D.judge.latency) % tr.length
  local b = t / tr.beat
  return math.floor(b), b % 1
end

function M.beatLen(id) return tracks[id].beat end
function M.streak(id) return tracks[id].streak end
function M.loopLen(id) return tracks[id].length end

-- 掛け声を1つ、直前と違うものから選んで鳴らす
function M.shout()
  manga.pop()
  if not heys or #heys == 0 then return end
  local i
  if lastHey then
    heys[lastHey]:stop()
    i = love.math.random(#heys - 1)
    if i >= lastHey then i = i + 1 end
  else
    i = love.math.random(#heys)
  end
  lastHey = i
  heys[i]:play()
end

-- 一押しを判定する。t は M.clock の値
function M.judge(id, t)
  local tr, st = tracks[id], D.stations[id]
  local P = st.period * tr.beat
  local d, i = M.offset((t - D.judge.latency) % tr.length, P)
  i = i % math.floor(tr.length / P + 0.5)
  local g = M.grade(d)
  local power = D.judge.power[g]
  if tr.last == i and simT - tr.lastAt < tr.length / 2 then
    g, power = "off", D.judge.mashPower
  end
  tr.last, tr.lastAt = i, simT
  if hits[g] then hits[g]:clone():play() end -- clone なので速い連打でも前の音が切れない
  if g == "perfect" then
    tr.streak = tr.streak + 1
    if tr.streak % D.judge.heyEvery == 0 and #heys > 0 then M.shout() end
  else
    tr.streak = 0
  end
  return g, power, d
end

local saved = 0
function M.setSaved(n) saved = n end

-- 使えない持ち場の音は消す
local closed = { net = true }
function M.setOpen(id, on) closed[id] = not on end

-- 助けた人の声: 応える声をもう1本、少し遅らせて重ねる
local function echo(tr, V, duck)
  local base = saved > 0 and ((vocalOn and tr.src.vcrowd) or tr.src.crowd) or nil
  if tr.echoOf ~= base then
    if tr.echo then tr.echo:stop() end
    tr.echo, tr.echoOf = nil, base
    if base then
      tr.echo = base:clone()
      tr.echo:setVolume(0)
      tr.echo:play()
      tr.echo:seek((base:tell("seconds") + tr.length - V.echoDelay) % base:getDuration("seconds"))
    end
  end
  if tr.echo then tr.echo:setVolume(tr.vol * tr.crowdVol * V.echo * duck) end
end

-- 集まる仕事(gather.lua): その持ち場は遠くでも聞こえ、あなたが欠けている間は応える声が薄い
local gatherId, gatherMissing = nil, false
function M.gather(id, missing) gatherId, gatherMissing = id, missing end

-- near: いちばん近い持ち場、counts: 持ち場ごとの人数
function M.update(dt, near, counts)
  simT = simT + dt
  local V, duck = D.volume, shout.update(dt)
  for id, tr in pairs(tracks) do
    -- しばらく押さなければ連続は切れる
    if tr.streak > 0 and simT - tr.lastAt > tr.beat * D.stations[id].period * 2.5 then tr.streak = 0 end
    local want = closed[id] and 0 or id == near and V.near or V.far
    if id == gatherId and not closed[id] then want = math.max(want, D.gather.callVol) end
    tr.vol = tr.vol + (want - tr.vol) * math.min(1, dt * 4)
    local crowd = V.crowdBase + V.crowdCrew * math.min(1, (counts[id] or 0) / D.crewMax)
      + V.crowdStreak * math.min(1, tr.streak / 8) + V.crowdSaved * saved
    if id == gatherId then crowd = crowd * (gatherMissing and D.gather.hole or D.gather.full) end
    tr.crowdVol = tr.crowdVol + (crowd - tr.crowdVol) * math.min(1, dt * 3)
    if tr.src then
      tr.src.drum:setVolume(tr.vol * V.drum * duck)
      -- 合成の声と歌声は両方回しておき、使うほうだけ音を出す(切り替えても拍がずれない)
      for k, gain in pairs({ caller = V.caller, crowd = tr.crowdVol }) do
        local v = tr.src["v" .. k]
        tr.src[k]:setVolume(vocalOn and v and 0 or tr.vol * gain * duck)
        if v then v:setVolume(vocalOn and tr.vol * gain * duck or 0) end
      end
      echo(tr, V, duck)
      if id == "stomp" then stepVerse(tr) end
    end
  end
end

return M
