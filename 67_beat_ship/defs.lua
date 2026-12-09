-- 調整で変わるものは全部ここ
local D = {}

D.sampleRate = 44100

D.judge = {
  perfect = 0.07, good = 0.14,          -- 秒
  power = { perfect = 1.0, good = 0.6, off = 0.2 },
  mashPower = 0.05,                      -- 同じ拍を2回叩いたとき
  latency = 0.03,                        -- 音が耳に届くまでの遅れ。判定が早めに出るなら増やす
  heyEvery = 8,                          -- ピタリ何連続ごとに「ヘイ!」
}

D.volume = { near = 1.0, far = 0.12, drum = 1.0, caller = 0.7,
  crowdBase = 0.2, crowdCrew = 0.5, crowdStreak = 0.3,
  crowdSaved = 0.15, echo = 0.8, echoDelay = 0.045, hey = 0.9, master = 0.9,  -- crowdSaved・echo = 助けた人ぶんの声の厚み
  hit = { perfect = 0.85, good = 0.6, off = 0.4 } }  -- 叩いた瞬間の打撃音

-- 叩いた瞬間の演出。grade ごとに 破片の数、画面の沈み(px)、閃光の濃さ
D.fx = {
  grade = {
    perfect = { bits = 26, sink = 7, flash = 0.14 },
    good = { bits = 11, sink = 3, flash = 0 },
    off = { bits = 5, sink = 0, flash = 0, grey = true },
  },
  gravity = 760, sinkDecay = 0.07, flashDecay = 0.06,
  textPunch = 0.9, textPunchTime = 0.12,   -- 判定の文字が大きく出て縮む量と時間
}

-- 持ち場の道具の反応(react.lua)。strength = 判定ごとの強さ、life = 消えるまでの秒
D.react = {
  strength = { perfect = 1.0, good = 0.55, off = 0 }, life = 0.5,
  -- 育つ(grow.lua)。steps = 何連続ピタリで段が上がるか、boost = 最大段で反応が何割増しか
  -- rise/fall = 熱が上がる/冷める速さ、burst = 段が上がった放射の秒
  grow = { steps = { 4, 8, 16 }, boost = 0.8, rise = 6, fall = 2, burst = 0.6 },
  chain = { travel = 0.26 },                                  -- 巻き上げ機: 光が鎖の先まで届く秒
  rope = { travel = 0.09, snap = 46, decay = 0.13, shake = 6 }, -- 帆の綱: snap = 帆がふくらむ px
  pipe = { travel = 0.11, outX = 1172, outY = 474 },          -- ポンプ: out = 舷側の水の出口
  deck = { height = 13, speed = 900, hop = 0.24, reach = 560 }, -- 踏み鳴らし: 板が浮く px と波の速さ(px/秒)
}

D.world = { deckY = 440, holdY = 580, ladderX = 760, ladderHalf = 28,
  minX = 215, maxX = 1085, walkSpeed = 210 }

D.crewCount = 12
D.crewMax = 6          -- 応える声が最大になる人数
D.crewPower = 0.25     -- 船員1人が1拍で出す力(プレイヤーのピタリ = 1)
D.crewReassign = 4     -- 割り振り直しの間隔(秒)

-- 集まる仕事(gather.lua)。min = 何人割り当てられたら「集まる仕事」か、keep = 何人減っても続けるか
-- alone = あなたが欠けている間の船員の力の倍率(引き揚げなら滑り戻りとほぼ釣り合う)
-- callVol = 集まった持ち場が遠くでも聞こえる音量、hole / full = 応える声の倍率(欠けている間 / そろったとき)
-- count = 入ったとき音頭取りが拍で数える言葉、every = 何拍ごとに数え直すか、holdMax = 溜めて待つ最長の秒
-- burst = 待っていた一斉の一引き(船員の何拍分)、snap = 空いた場所へ体が収まる速さ、call = 手招きの言葉
-- sink / flash = 画面の沈みと光、syncTime = 全員が打ち下ろしをそろえる秒、stumbleTime = よろける秒
D.gather = { min = 5, keep = 1, alone = 0.3, callVol = 0.45, hole = 0.45, full = 1.2,
  count = { "セー", "ノッ!" }, every = 16, holdMax = 4, burst = 3, word = "ソーレッ!", snap = 6,
  call = "おーい、こっちだ!", joinedShow = 2,
  burstSink = 16, burstFlash = 0.18, stompSink = 9, syncTime = 0.35, stumbleTime = 0.6 }

-- 画面下の拍の輪。style は arc(灯りの弧) compass(羅針盤) swell(うねり) crowd(大勢の灯)
D.ring = {
  x = 292, y = 668, scale = 0.75, back = 50, flash = 0.34,  -- flash = 拍の直後に光る秒数
  style = { capstan = "compass", halyard = "crowd", pump = "arc", stomp = "swell", net = "swell" },
}

-- 画面下の操作パネル(panel.lua)。guideR = 巻き上げ機のまわりに出す回し方の目印の半径
D.panel = { x = 240, y = 624, w = 800, h = 90, demoX = 420, textX = 500, inputX = 955, guideR = 58 }

-- period = 狙いの拍の間隔(2 なら小節の頭だけ)。floor: 1=甲板 2=船倉
D.order = { "capstan", "halyard", "pump", "stomp", "net" }
D.stations = {
  capstan = { name = "巻き上げ機", x = 990, floor = 1, half = 70, bpm = 76, period = 1,
    how = "押したまま 回す", sub = "まわりをぐるぐる ・ 1拍で ¼ 周 ・ スペースでもよい" },
  halyard = { name = "帆の綱", x = 650, floor = 1, half = 50, bpm = 88, period = 2,
    how = "押して 下へ引く", sub = "2拍に1回、重く引き切る ・ S の3連打でもよい(3打目を拍に)" },
  pump = { name = "ポンプ", x = 870, floor = 2, half = 60, bpm = 112, period = 1,
    how = "上下に 振る", sub = "折り返しを拍に ・ W と S の交互でもよい" },
  stomp = { name = "甲板の踏み鳴らし", x = 370, floor = 1, half = 90, bpm = 104, period = 1,
    how = "スペースで 踏む", sub = "毎拍 ・ クリックでもよい" },
  -- 漁場にいる間だけ使える持ち場
  net = { name = "網", x = 245, floor = 1, half = 34, bpm = 66, period = 1,
    how = "Q と E を 交互に", sub = "重い拍で、右手左手と手繰る ・ 左右のクリックでもよい" },
}

D.work = { capstanStep = math.pi / 2, capstanMinR = 18, haulPull = 120, pumpSwing = 40, pumpBack = 10,
  haulTaps = 3, haulTapGap = 0.3 } -- 帆の綱のキー: 3連打で1回引く。打つ間がこの秒を超えたら数え直し

-- CPU プレイ(C で切り替え、./run.sh --cpu で最初から)。jitter = 拍とのずれの標準偏差(秒)
D.cpu = { jitter = 0.035, bias = 0.0, skip = 0.03, rethink = 2.0, switchRatio = 1.3, switchMargin = 0.15,
  fishFull = 0.9, fishFlood = 0.7 }  -- 漁: この量か浸水で CPU は引き返す

-- 力1あたりの効き目
D.effect = { chest = 1 / 130, net = 1 / 22, anchor = 1 / 40, sail = 0.05, sailSlip = 0.012, pump = 0.012, yard = 0.045 }

-- 声(加算合成の「アー」)
D.voice = { formants = { 700, 1200 }, width = 150, floor = 0.08, maxHz = 4000,
  vibHz = 5, vibCent = 15, attack = 0.04, release = 0.08,
  crowd = 6, detuneCent = 12, jitter = 0.02 }

-- 掛け声「ヘイ!」。voices = 声の高さ(Hz)、e/i = 母音の響き(Hz)、glide = 「エ→イ」が動く区間(0..1)
D.hey = { length = 0.45, breath = 0.07, breathGain = 0.5, dur = 0.34,
  voices = { 262, 277, 294, 330, 349, 392, 220 },
  e = { 560, 1850, 2550 }, i = { 320, 2300, 3000 }, gain = { 1.0, 0.8, 0.4 }, glide = { 0.4, 0.75 },
  -- 掛け声は下の合成2つ+録音2つから、直前と違うものをランダムに鳴らす
  -- rise = 出だしの上げ、up = 最後の跳ね上げ(0.28 ≒ 長3度)、fall = 最後の下げ、release = 消え際の長さ
  shapes = {
    { rise = 0.04, up = 0.28, fall = 0, release = 0.15 },
    { rise = 0.12, up = 0, fall = 0.05, release = 0.3 },
  },
  -- 録音(Freesound、CC0)。gain = 音量の差を揃える倍率(1 まで)
  files = {
    { path = "sound/hey_jace.mp3", gain = 1.0 },
    { path = "sound/hey_khenshom.mp3", gain = 1.0 },
  } }

-- ===== 歌 ===== {音名, 拍数}。call を音頭取りが歌い、同じ節を大勢が応える
local function cat(...)
  local r = {}
  for _, l in ipairs({ ... }) do for _, n in ipairs(l) do r[#r + 1] = n end end
  return r
end

-- Drunken Sailor(伝承曲・パブリックドメイン) D ドリアン
local line1 = { {"A4",.5},{"A4",.25},{"A4",.25},{"A4",.5},{"A4",.25},{"A4",.25}, {"A4",.5},{"D4",.5},{"F4",.5},{"A4",.5} }
local line2 = { {"G4",.5},{"G4",.25},{"G4",.25},{"G4",.5},{"G4",.25},{"G4",.25}, {"G4",.5},{"C4",.5},{"E4",.5},{"G4",.5} }
local line3 = { {"A4",.5},{"A4",.25},{"A4",.25},{"A4",.5},{"A4",.25},{"A4",.25}, {"A4",.5},{"B4",.5},{"C5",.5},{"D5",.5} }
local line4 = { {"C5",.5},{"A4",.5},{"G4",.5},{"E4",.5}, {"D4",1},{"D4",1} }

D.songs = {
  stomp = cat(line1, line2, line3, line4),
  -- 仮の節(書き換える前提)。拍数の合計は period の倍数にする
  capstan = { {"D3",1},{"F3",1},{"A3",1.5},{"G3",.5}, {"F3",1},{"E3",1},{"D3",2} },
  halyard = { {"A3",1.5},{"G3",.5},{"A3",2}, {"C4",1},{"A3",1},{"D3",2} },
  pump = { {"D3",.5},{"D3",.5},{"F3",.5},{"D3",.5},{"G3",1},{"F3",1}, {"E3",.5},{"E3",.5},{"G3",.5},{"E3",.5},{"D3",2} },
  net = { {"D3",1},{"A3",1},{"G3",1},{"A3",1}, {"F3",1},{"E3",1},{"D3",2} },
}

-- ===== 歌声(VOICEVOX) ===== 直したら uv run tools/gen_vocal.py で作り直す(set と caller は作り直し不要)
-- 遊んでいる最中: L = 歌詞の切り替え、V = 声の切り替え(4人 → 合成の声)
D.vocal = {
  set = "en",                      -- 起動時の歌詞。sets の id
  caller = "青山龍星",              -- 起動時の音頭取り。candidates の中から
  candidates = { "青山龍星", "玄野武宏", "麒ヶ島宗麟", "剣崎雌雄" },
  crowd = { "青山龍星", "玄野武宏", "麒ヶ島宗麟", "剣崎雌雄", "青山龍星", "玄野武宏" },
  transpose = -5,                  -- 全体の高さ(半音)。もっと低くするなら -7 など
  octave = { stomp = -1 },         -- この曲は節が高く書いてあるので1オクターブ下げる
  queryShift = 12,                 -- 低音が崩れないように、この半音ぶん高く音程の線を作ってから下ろす
  detuneCent = 14, jitter = 0.025, -- 大勢のばらつき(セント, 秒)
  callerPeak = 0.6, crowdPeak = 0.75,
}

-- 歌詞のセット。書き方は2通り:
--   1文字ずつ(「しゃ」は1つ): 音符1つに1文字
--   / 区切り: 音符1つに1区切り。区切りの中の複数の文字は1音符を分け合う。* の付いた文字を長く歌う(無ければ先頭)
D.vocal.sets = {
  { id = "ja", label = "日本語", lyrics = {   -- 仮の詞
    stomp = "のんだくれをどうする ふなぞこにほうりこめ おきるまでみずかけろ あさがくるぞ",
    capstan = "まわせいかりを",
    halyard = "ひけよほづな",
    pump = "くみだせみず そこのみず",
    net = "あみをたぐれよ",
  } },
  { id = "en", label = "英語(カタカナ読み)", lyrics = {   -- stomp は伝承の詞、ほかは仮
    stomp = "ワッ/シェル/ウィ/ドゥ/ウィ/ザ/ジュ*ラン/ケン/セイ/ラ/"   -- What shall we do with the drunken sailor
      .. "ワッ/シェル/ウィ/ドゥ/ウィ/ザ/ジュ*ラン/ケン/セイ/ラ/"
      .. "ワッ/シェル/ウィ/ドゥ/ウィ/ザ/ジュ*ラン/ケン/セイ/ラ/"
      .. "アー/リー/イン/ザ/モー/ニン",                              -- Early in the morning
    capstan = "ヒーヴ/ア/ウェイ/エンド/ホール/ア/ウェイ",              -- Heave away and haul away
    halyard = "ホール/オン/ザ/ボー/リン/ホール",                       -- Haul on the bowline, haul
    pump = "パンプ/ア/ウェイ/マイ/ブ/リー/ボイズ/エン/パンプ/ハー/ジュ*ライ",  -- Pump away my bully boys and pump her dry
    net = "ホール/アップ/ザ/ネッ/ト/マイ/ボイズ",                     -- Haul up the net, my boys
  } },
}

-- 踏み鳴らしの歌の替え詞(英語のときだけ)。毎周ランダムに1つ選ぶ。最初の1周は sailor(上の lyrics.stomp)
-- 1行 = 音符10個(/ 区切りを10個)。音頭取りは「この行×3 + early」を歌い、大勢が同じ詞で応える
-- 区切りは仮(耳で直す前提)。直したら uv run tools/gen_vocal.py verses(1つだけなら verses longboat)
-- 注意: 短い音符(0.25拍)の直後の区切りに * を付けると、前の字が拍より手前に食い込み VOICEVOX が 500 で落ちる(plug で起きた)
D.vocal.early = "アー/リー/イン/ザ/モー/ニン"   -- Early in the morning
D.vocal.verses = {
  { id = "sailor",    text = "What shall we do with the drunken sailor?" },   -- 上の lyrics.stomp のファイルを使う
  { id = "longboat",  text = "Put him in the longboat 'til he's sober",       kana = "プッ/ヒミン/ザ/ロン/ボー/ト/ティル/ヒズ/ソー/バ" },
  { id = "bail",      text = "Put him in the longboat and make him bail her", kana = "プッ/ヒミン/ザ/ロン/ボー/ト/エン/メイ*キム/ベイ/ラー" },
  { id = "soldier",   text = "What shall we do with a drunken soldier?",      kana = "ワッ/シェル/ウィ/ドゥ/ウィ/ザ/ジュ*ラン/ケン/ソウ/ジャ" },
  { id = "guardroom", text = "Put him in the guard room 'til he gets sober",  kana = "プッ/ヒミン/ザ/ガー/ド/ルーム/ティル/ヒゲッツ/ソー/バ" },
  { id = "scuppers",  text = "Put him in the scuppers with a hosepipe on him", kana = "プッ/ヒミン/ザ/スカ/パズ/ウィザ/ホーズ/パイ/ポン/ニム" },
  { id = "bed",       text = "Put him in bed with the captain's daughter",    kana = "プッ/ヒ/ミン/ベッド/ウィ/ザ/キャプ/テンズ/ドー/タ" },
  { id = "plug",      text = "Pull out the plug and wet him all over",        kana = "プル/アウ/ザ/プラグ/エン/ウェッ/ティム/オー/ロー/ヴァ" },
  { id = "taffrail",  text = "Tie him to the taffrail when she's yardarm under", kana = "タイ/ヒム/トゥザ/タフ/レイ/ウェンシーズ/ヤー/ダーム/アン/ダー" },
  { id = "bowline",   text = "Heave him by the leg in a runnin' bowline",     kana = "ヒー/ヴィム/バイザ/レッ/グィ/ナ/ラ/ニン/ボウ/リン" },
  { id = "razor",     text = "Scrape the hair off his chest with a hoop-iron razor", kana = "スクレイ/ザ/ヘア/ロフ/ヒズ/チェス/ウィザフー/パイアン/レイ/ザ" },
  { id = "saltwater", text = "Give 'im a dose of salt and water",             kana = "ギ/ヴィ/マ/ドウ/ソ/ヴ/ソル/テン/ウォー/タ" },
  { id = "plaster",   text = "Stick on his back a mustard plaster",           kana = "スティ/コン/ニズ/バッ/ク/ア/マス/タード/プラス/タ" },
  { id = "keep",      text = "Keep him there and make 'im bail 'er",          kana = "キー/ピ/ム/ゼア/エン/ド/メイ/キム/ベイ/ラー" },
  { id = "ropeend",   text = "Give 'im a taste of the bosun's rope-end",      kana = "ギ/ヴィ/マ/テイ/ス/トヴザ/ボー/スンズ/ロー/ペンド" },
  { id = "skipper",   text = "What'll we do with a Limejuice skipper?",       kana = "ワッ/トゥル/ウィ/ドゥ/ウィ/ザ/ライム/ジュース/スキッ/パ" },
  { id = "flipper",   text = "Soak him in oil till he sprouts a flipper",     kana = "ソー/キ/ミン/オイル/ティル/ヒ/スプラウ/ツァ/フリッ/パ" },
  { id = "sheba",     text = "What shall we do with the Queen o' Sheba?",     kana = "ワッ/シェル/ウィ/ドゥ/ウィ/ザ/クイー/ノ/シー/バ" },
  { id = "mary",      text = "What shall we do with the Virgin Mary?",        kana = "ワッ/シェル/ウィ/ドゥ/ウィ/ザ/ヴァー/ジン/メ/リー" },
}

-- 掛け声のマンガ文字(manga.lua)。ハイッ・セイッなどが画面に出る
D.manga = {
  words = { "ハイッ!", "セイッ!", "ヘイッ!", "ソレッ!", "ヨイショッ!", "ホイッ!" },
  font = "fonts/GAGAGAGA-FREE.otf",    -- ガガガガ FREE(カタカナ専用。無い字はヒラギノ W9)
  size = 96, life = 0.9, max = 3,
  popTime = 0.14, popBoost = 0.7,      -- 出だしの拡大(0.7 = +70%)と、縮む秒
  shake = 5, tilt = 0.22,              -- 震える幅(px)と、傾きの最大(ラジアン)
  outline = 6, edge = 4, rays = 18,    -- 黒ふちの太さ、その外の白ふち、集中線の本数
  area = { 260, 170, 1020, 360 },      -- 出る範囲 x1, y1, x2, y2(画面の座標)
}

-- ===== 出港の掛け声と着港の歓声 ===== 言葉や声を直したら uv run tools/gen_shout.py で作り直す
D.shout = {
  lines = {   -- 歌詞のセット(L キー)ごとの、音頭取りの一声と皆の応え
    ja = { call = "出港だー!", answer = "おーー!" },
    en = { call = "アンカーズ、アウェイ!", answer = "エイ、エイ、サー!" },
  },
  answerAt = 1.7, answerDur = 1.6,   -- 応えが始まる秒と、その長さ
  cheers = { "わああー!", "やったー!", "うおおー!", "いえーーい!", "ばんざーい!", "着いたぞー!" },
  cheerDur = 5.5,
  caller = 81,                       -- VOICEVOX の話し声の番号(81 = 青山龍星・熱血)
  crowd = { 13, 11, 39, 21, 53, 12, 32, 83 },
  volume = 1.0, duck = 0.3,          -- duck = 声が出ている間の歌と太鼓の大きさ
}

-- ===== 天気 ===== dur=nil は錨が上がるまで。windDir はラジアン(帆桁を合わせる向き)
-- 航海の物語(voyage.lua)。routes を順にめぐる。to = 行き先、why = 向かう理由(どちらも仮。自分の言葉に直す)
D.voyage = {
  routes = {
    -- goal = 途中で起きる目的の仕事("rescue" = 漂流者を助ける、"fishing" = 漁、"home" = 客を故郷へ、"salvage" = 宝箱を引き揚げる。消せばただ進む航海)
    { to = "対岸の港", why = "拾った人を陸へ送る", goal = "rescue" },
    { to = "母港", why = "待つ人のもとへ帰る", goal = "rescue" },
    { to = "母港", why = "漁に出る", goal = "fishing" },
    { to = "客の故郷", why = "客を故郷へ運ぶ", goal = "home" },
    { to = "母港", why = "沈んだ宝箱を引き揚げる", goal = "salvage" },
  },
  start = 5,                      -- 起動して最初の航海の行き先(routes の番号)。港では Tab で切り替え
  sightAt = 0.55,                 -- 航路のここまで来ると「灯りが見えた」
  cheer = 4.5, cheerEvery = 1.2,  -- 着いたときの歓声の長さと間隔(秒)
  cardDelay = 3, cardTime = 20,   -- 着いて何秒後に日誌が出て、何秒で閉じるか(Enter でも閉じる)
  banner = 3.5,                   -- 「灯りが見えた」を出す秒数
  bookRows = 10,                  -- J で開く日誌に出す枚数
}

-- 漂流者を助ける(rescue.lua)。at = 航路のここで人影を見つける。saved = 助ける人数、rowers = あなた以外の漕ぎ手
-- out / back = 行きと帰りに要る力(あなたのピタリ = 1)、drift = 波に1秒で押し戻される量、pull = 櫂を引く距離(px)
-- lower / pickup / board = ボートを下ろす・引き上げる・船に戻る場面の秒数
D.rescue = { at = 0.34, saved = 2, rowers = 3, out = 10, back = 13, drift = 0.1, pull = 120,
  lower = 3.5, pickup = 3, board = 3.5 }

-- 漁に出る(fishing.lua)。at = 航路のここが漁場。catch = ひと網で船倉が埋まる割合、count = 満杯の匹数
-- weather = 漁場に留まった秒で天気が変わる(stage は下の D.stages の番号)
-- 満杯の船に効くもの: sink = 沈む px、leak = 1秒の浸水の増え、drag = 船足が落ちる割合
-- 浸水が spillAt を超えると魚が流れる(spill = 速さ)。unload = 港で荷揚げにかかる秒
D.fishing = { at = 0.1, catch = 0.1, count = 800, sink = 28, leak = 0.016, drag = 0.35,
  spillAt = 0.6, spill = 0.18, unload = 8,
  weather = { { at = 0, stage = 2 }, { at = 30, stage = 3 }, { at = 60, stage = 4 } } }

-- 宝箱のサルベージ(salvage.lua)。at = 航路のここが沈没地点。slip = 1秒で綱が滑り戻る量、stormSlip = 雨で滑りが増える割合
-- depth = 表示上の深さ(m)。weather = 引き揚げにかかった秒で天気が変わる。openAt = 着いて何秒で蓋が開くか
-- davitX / topY / bottomY = 吊る位置と高さ、deckX = 甲板で置く場所、swing = 甲板へ振り込む秒
D.salvage = { at = 0.3, slip = 0.006, stormSlip = 1.0, depth = 40, openAt = 0.8,
  davitX = 1215, topY = 400, bottomY = 700, deckX = 840, swing = 1.6,
  weather = { { at = 0, stage = 2 }, { at = 25, stage = 3 }, { at = 50, stage = 4 } } }

-- 客を故郷へ運ぶ(passenger.lua)。x = 客の甲板の場所、half = そばと見なす幅。怖さは 0〜1
-- 怖くなる(1秒あたり): rain = 雨、roll = 揺れ、flood = floodAt を超えた浸水。bolt = 稲光1回ぶん
-- 落ち着く: ease = 雨でないとき(1秒)、crew = 近くの仲間1人(1秒)、close = そばで歌うピタリ1回、work = 持ち場のピタリ1回
-- reach / holdFar / minReach = 持ち場の歌が遠さで弱まる具合。flight = 音符が届く秒
-- scared 以上でおびえ、calm を下回ると落ち着く。join = これだけ歌が届いて落ち着くと一緒に歌い出す
-- 着いた後: bow = 手を振る舳先、walk = 歩く速さ、ashore = 何秒後に岸へ降りるか、shaken = これ以上おびえていた秒数なら手の振りが小さい
D.passenger = { x = 550, half = 50,
  rain = 0.045, roll = 0.3, flood = 0.1, floodAt = 0.35, bolt = 0.09,
  ease = 0.04, crew = 0.003, close = 0.07, work = 0.035, reach = 900, holdFar = 300, minReach = 0.35, flight = 0.7,
  scared = 0.66, calm = 0.33, join = 0.6,
  bow = 1062, walk = 220, ashore = 12, shaken = 12 }

-- 連続ピタリで船足が伸びる。from 連続を超えると効き始め、full 連続で最大(船の速さが max 割増し)
-- rise / fall = 1秒あたりに乗る/抜ける量(fall が小さいほど、持ち場を移っても勢いが残る)
D.surge = { from = 3, full = 16, max = 0.6, rise = 0.5, fall = 0.12 }

-- len = その海を抜けるのに要る距離(速さ1で1秒 = 1)。働くほど早く抜ける
D.stages = {
  { name = "港", len = nil, wind = 0.15, windDir = 0.0, leak = 0.000, roll = 0.008,
    top = {0.42,0.66,0.90}, bottom = {0.82,0.90,0.96}, sea = {0.12,0.38,0.52}, rain = 0, bolt = 0 },
  { name = "凪", len = 10, wind = 0.35, windDir = 0.5, leak = 0.004, roll = 0.012,
    top = {0.30,0.58,0.90}, bottom = {0.74,0.88,0.97}, sea = {0.08,0.36,0.56}, rain = 0, bolt = 0 },
  { name = "風", len = 28, wind = 0.75, windDir = -0.8, leak = 0.010, roll = 0.032,
    top = {0.24,0.20,0.46}, bottom = {0.98,0.55,0.30}, sea = {0.14,0.20,0.40}, rain = 0, bolt = 0 },
  { name = "嵐", len = 28, wind = 1.00, windDir = 0.9, leak = 0.035, roll = 0.080,
    top = {0.03,0.04,0.09}, bottom = {0.15,0.19,0.27}, sea = {0.04,0.10,0.18}, rain = 1, bolt = 1 },
  { name = "夜明け", len = 14, wind = 0.55, windDir = 0.1, leak = 0.006, roll = 0.020,
    top = {0.36,0.44,0.68}, bottom = {1.00,0.76,0.56}, sea = {0.20,0.32,0.48}, rain = 0, bolt = 0 },
}

return D
