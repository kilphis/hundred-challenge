-- 波形合成。全部 float 配列に足し込んでから SoundData(16bit)にする
local ffi = require("ffi")
local D = require("defs")
local S = {}
local SR = D.sampleRate
local TAB = 2048
local floor, sin, exp, pi, random = math.floor, math.sin, math.exp, math.pi, math.random

local function buffer(n) return { n = n, d = ffi.new("float[?]", n) } end
S.buffer = buffer

-- src を dst の位置 at(サンプル)へ。はみ出しはループの頭に回り込む
local function mix(dst, src, at, gain)
  local n, d, s = dst.n, dst.d, src.d
  for i = 0, src.n - 1 do
    local j = (at + i) % n
    d[j] = d[j] + s[i] * gain
  end
end

-- 低くて重い足踏み(この作品の芯)
function S.stomp()
  local b = buffer(floor(0.45 * SR))
  local phase, lp = 0, 0
  local a = 1 - exp(-2 * pi * 900 / SR)
  math.randomseed(11)
  for i = 0, b.n - 1 do
    local t = i / SR
    local f = 120 * (45 / 120) ^ math.min(t / 0.12, 1)
    phase = phase + 2 * pi * f / SR
    local x = sin(phase) * exp(-t / 0.13) * math.min(t / 0.003, 1)
    lp = lp + a * ((random() * 2 - 1) - lp)
    if t < 0.03 then x = x + lp * 1.3 * (1 - t / 0.03) end           -- 靴底が木を打つ
    if t < 0.08 then x = x + sin(2 * pi * 180 * t) * 0.4 * exp(-t / 0.028) end -- 胴鳴り
    local tail = math.min((0.45 - t) / 0.03, 1)
    b.d[i] = math.tanh(2.0 * x) * tail
  end
  return b
end

function S.wood()
  local b = buffer(floor(0.07 * SR))
  for i = 0, b.n - 1 do
    local t = i / SR
    b.d[i] = (sin(2 * pi * 620 * t) + 0.5 * sin(2 * pi * 1130 * t)) * exp(-t / 0.012) * math.min(t / 0.001, 1)
  end
  return b
end

-- プレイヤーが叩いた瞬間の打撃音
function S.hit(grade)
  local len = grade == "perfect" and 0.6 or (grade == "good" and 0.3 or 0.12)
  local b = buffer(floor(len * SR))
  if grade == "off" then -- こもった鈍い木音
    local lp, a = 0, 1 - exp(-2 * pi * 450 / SR)
    math.randomseed(23)
    for i = 0, b.n - 1 do
      local t = i / SR
      lp = lp + a * ((random() * 2 - 1) - lp)
      b.d[i] = (sin(2 * pi * 150 * t) + lp * 2) * exp(-t / 0.022) * math.min(t / 0.002, 1)
    end
    return b
  end
  local stomp, wood = S.stomp(), S.wood()
  local low = grade == "perfect" and 1 or 0.55
  for i = 0, math.min(b.n, stomp.n) - 1 do b.d[i] = stomp.d[i] * low end
  for i = 0, wood.n - 1 do b.d[i] = b.d[i] + wood.d[i] * (grade == "perfect" and 0.25 or 0.6) end
  if grade == "perfect" then -- 船の鐘(整数でない倍音)
    for i = 0, b.n - 1 do
      local t = i / SR
      local bell = sin(2 * pi * 880 * t) * exp(-t / 0.20) + 0.6 * sin(2 * pi * 2112 * t) * exp(-t / 0.10)
        + 0.35 * sin(2 * pi * 3010 * t) * exp(-t / 0.06)
      b.d[i] = b.d[i] + bell * 0.28 * math.min(t / 0.002, 1) * math.min((len - t) / 0.05, 1)
    end
  end
  return b
end

local STEP = { C = -9, D = -7, E = -5, F = -4, G = -2, A = 0, B = 2 }
function S.freq(name)
  return 440 * 2 ^ ((STEP[name:sub(1, 1)] + (tonumber(name:sub(-1)) - 4) * 12) / 12)
end

-- 母音「アー」の1周期を倍音の足し算で作る(音程ごとに一度だけ)
local tables = {}
local function wavetable(f)
  local key = floor(f + 0.5)
  if tables[key] then return tables[key] end
  local V = D.voice
  local t = ffi.new("float[?]", TAB)
  local peak = 0
  for k = 1, floor(V.maxHz / f) do
    local g = V.floor
    for _, c in ipairs(V.formants) do g = g + exp(-((k * f - c) / V.width) ^ 2 / 2) end
    local amp = g / k
    for i = 0, TAB - 1 do t[i] = t[i] + amp * sin(2 * pi * k * i / TAB + k * k * 0.3) end
  end
  for i = 0, TAB - 1 do peak = math.max(peak, math.abs(t[i])) end
  for i = 0, TAB - 1 do t[i] = t[i] / peak end
  tables[key] = t
  return t
end

-- 1声を足し込む。bend は終わりまでに下がる割合(掛け声用)
function S.sing(dst, at, f, dur, gain, bend)
  local V = D.voice
  local tab = wavetable(f)
  local len = floor((dur + V.release) * SR)
  local vib = 2 ^ (V.vibCent / 1200) - 1
  local ph, vph = random() * TAB, random() * 2 * pi
  local n, d = dst.n, dst.d
  for i = 0, len - 1 do
    local t = i / SR
    local env = math.min(t / V.attack, 1)
    if t > dur then env = env * (1 - (t - dur) / V.release) end
    local inc = f * TAB / SR * (1 + vib * sin(vph + 2 * pi * V.vibHz * t))
    if bend then inc = inc * (1 - bend * t / (dur + V.release)) end
    ph = (ph + inc) % TAB
    local j = (at + i) % n
    d[j] = d[j] + tab[floor(ph)] * env * gain
  end
end

-- 大勢の声。半分は1オクターブ下
function S.crowd(dst, at, f, dur, bend)
  local V = D.voice
  for v = 1, V.crowd do
    local cent = (random() * 2 - 1) * V.detuneCent
    local jit = floor((random() * 2 - 1) * V.jitter * SR)
    local oct = v % 2 == 0 and 0.5 or 1
    S.sing(dst, (at + jit) % dst.n, f * oct * 2 ^ (cent / 1200), dur, 1, bend)
  end
end

function S.peak(b)
  local p = 0
  for i = 0, b.n - 1 do p = math.max(p, math.abs(b.d[i])) end
  return p
end

function S.toSoundData(b, target)
  local p = S.peak(b)
  local k = p > 0 and target / p * 32767 or 0
  local sd = love.sound.newSoundData(b.n, SR, 16, 1)
  local ptr = ffi.cast("int16_t*", sd:getFFIPointer())
  for i = 0, b.n - 1 do ptr[i] = b.d[i] * k end
  return sd
end

-- 掛け声「ヘイ!」: 息の「h」のあと、母音を「エ」から「イ」へ動かす。数値は defs の D.hey
function S.hey(shape)
  local H = D.hey
  shape = shape or H.shapes[1]
  math.randomseed(5)
  local b = buffer(floor(H.length * SR))
  local function lerp(x, y, k) return x + (y - x) * k end
  for _, base in ipairs(H.voices) do
    local f0 = base * 2 ^ ((random() * 2 - 1) * 20 / 1200)
    local start = floor((H.breath * 0.7 + random() * 0.018) * SR)
    local len = floor(H.dur * SR)
    local ph, amp, count = random() * 2 * pi, {}, 0
    for i = 0, math.min(len, b.n - start) - 1 do
      local k = i / len
      local f = f0 * (1 + shape.rise * math.min(k / 0.25, 1) - shape.fall * math.max(0, k - 0.6) / 0.4
        + shape.up * (math.max(0, k - 0.45) / 0.55) ^ 1.5)
      ph = ph + 2 * pi * f / SR
      if i % 128 == 0 then -- 倍音の強さは母音の動きに合わせて時々計算し直す
        local m = math.max(0, math.min(1, (k - H.glide[1]) / (H.glide[2] - H.glide[1])))
        count = floor(3800 / f)
        for h = 1, count do
          local sum = 0.03
          for n = 1, 3 do
            local F = lerp(H.e[n], H.i[n], m)
            sum = sum + H.gain[n] * exp(-((h * f - F) / (60 + F * 0.07)) ^ 2)
          end
          amp[h] = sum / h ^ 0.4
        end
      end
      local x = 0
      for h = 1, count do x = x + amp[h] * sin(h * ph) end
      local env = math.min(k / 0.06, 1) * math.min((1 - k) / shape.release, 1)
      b.d[start + i] = b.d[start + i] + x * env
    end
  end
  -- 「h」の息。「エ」の響きのあたりだけを通した雑音
  local peak = S.peak(b)
  local lo, hi = 0, 0
  local al, ah = 1 - exp(-2 * pi * 2200 / SR), 1 - exp(-2 * pi * 500 / SR)
  local n = floor(H.breath * SR)
  for i = 0, n - 1 do
    local x = random() * 2 - 1
    lo = lo + al * (x - lo)
    hi = hi + ah * (lo - hi)
    b.d[i] = b.d[i] + (lo - hi) * peak * H.breathGain * sin(pi * i / n)
  end
  return S.toSoundData(b, 0.8)
end

-- 録音を読んで、前後の無音を詰め、モノラルにして音量を合成の掛け声と揃える
function S.sample(path)
  local src = love.sound.newSoundData(path)
  local ch, rate, count = src:getChannelCount(), src:getSampleRate(), src:getSampleCount()
  local mono, peak = ffi.new("float[?]", count), 0
  for i = 0, count - 1 do
    local x = 0
    for c = 1, ch do x = x + src:getSample(i, c) end
    mono[i] = x / ch
    peak = math.max(peak, math.abs(mono[i]))
  end
  local first, last = 0, count - 1
  while first < last and math.abs(mono[first]) < peak * 0.05 do first = first + 1 end
  while last > first and math.abs(mono[last]) < peak * 0.03 do last = last - 1 end
  first = math.max(0, first - floor(0.005 * rate))
  local n, fade = last - first + 1, floor(0.03 * rate)
  local sd = love.sound.newSoundData(n, rate, 16, 1)
  for i = 0, n - 1 do
    local env = math.min(1, i / 64, (n - 1 - i) / fade)
    sd:setSample(i, mono[first + i] * env * 0.8 / peak)
  end
  return sd
end

-- 掛け声の全種類。{ sd, gain } の並び
function S.heys()
  local list = {}
  for _, shape in ipairs(D.hey.shapes) do list[#list + 1] = { sd = S.hey(shape), gain = 1 } end
  for _, f in ipairs(D.hey.files) do list[#list + 1] = { sd = S.sample(f.path), gain = f.gain } end
  return list
end

-- 1持ち場ぶんの3本のループ: 太鼓 / 音頭取り / 応える船員(同じ長さ)
function S.station(id)
  local st, song = D.stations[id], D.songs[id]
  local callBeats = 0
  for _, note in ipairs(song) do callBeats = callBeats + note[2] end
  local beats = callBeats * 2
  local beat = 60 / st.bpm
  local n = floor(beats * beat * SR + 0.5)
  local drum, caller, crowd = buffer(n), buffer(n), buffer(n)
  local stomp, wood = S.stomp(), S.wood()
  for i = 0, beats - 1 do
    mix(drum, stomp, floor(i * beat * SR), i % st.period == 0 and 1 or 0.55)
    mix(drum, wood, floor((i + 0.5) * beat * SR), 0.12)
  end
  math.randomseed(67)
  local pos = 0
  for _, note in ipairs(song) do
    local f, dur = S.freq(note[1]), note[2] * beat * 0.88
    S.sing(caller, floor(pos * beat * SR), f, dur, 1)
    S.crowd(crowd, floor((pos + callBeats) * beat * SR), f, dur)
    pos = pos + note[2]
  end
  return { beats = beats, beat = beat, length = n / SR,
    peaks = { S.peak(drum), S.peak(caller), S.peak(crowd) },
    drum = S.toSoundData(drum, 0.95), caller = S.toSoundData(caller, 0.5),
    crowd = S.toSoundData(crowd, 0.7) }
end

return S
