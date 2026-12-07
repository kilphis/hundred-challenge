<CsoundSynthesizer>
; MIDI の楽譜を読んで、ピアノっぽい音をコードで作って鳴らす
; 使い方: ./run.sh   (→ out.wav を作って再生)

<CsOptions>
-d -m0 -W
</CsOptions>

<CsInstruments>
sr     = 48000   ; sample rate: 1秒を何個の数で表すか
ksmps  = 32      ; 何サンプルごとに制御値を更新するか
nchnls = 2       ; 出力はステレオ
0dbfs  = 1       ; 音の大きさの上限を 1 とする

; どの MIDI チャンネルを、どの楽器(instr)で鳴らすか
; 楽器の番号: 1 = ピアノ, 2 = トランペット, 3 = バイオリン
; ensemble.mid (split.py が作る) は楽器ごとにチャンネルが分かれている
massign 1, 3     ; チャンネル1 → instr 3 バイオリン
massign 2, 2     ; チャンネル2 → instr 2 トランペット
massign 3, 1     ; チャンネル3 → instr 1 ピアノ

gaRevL init 0    ; 残響に送る音のたまり場 (global audio)
gaRevR init 0

; ---- ピアノっぽい楽器: 音符1つにつき1回呼ばれる ----
instr 1
  icps cpsmidi              ; cycles per second: MIDI の音番号 → 周波数(Hz)
  ivel veloc 0, 1           ; velocity: 打鍵の強さ 0〜1
  inote notnum              ; 音番号 (60 = 真ん中のド)

  iamp = 0.20 * (0.3 + 0.7*ivel)
  idec = 1.5 + 4 * (108 - inote) / 87   ; 低い音ほど長く響く

  ; 倍音を4本重ねる。本物の弦は少しずつ高めにずれる(inharmonicity)
  ib  = 0.0003
  a1  poscil 1.00, icps
  a2  poscil 0.45, icps * 2 * sqrt(1 + ib*4)
  a3  poscil 0.25, icps * 3 * sqrt(1 + ib*9)
  a4  poscil 0.12, icps * 4 * sqrt(1 + ib*16)

  abright expon 1, 0.5, 0.15            ; 高い倍音は先に消える
  aatk    linseg 0, 0.004, 1            ; 叩いた瞬間の立ち上がり 4ms
  aenv    expsegr 1, idec, 0.001, 0.25, 0.0001  ; 減衰 + 鍵盤を離したら0.25秒で消える

  asig = (a1 + (a2 + a3 + a4) * abright) * aatk * aenv * iamp

  ipan = (inote - 21) / 87              ; 低音は左、高音は右
  aL = asig * sqrt(1 - ipan)
  aR = asig * sqrt(ipan)
  outs aL, aR
  gaRevL += aL * 0.25
  gaRevR += aR * 0.25
endin

; ---- トランペットっぽい楽器 ----
; ピアノとの違い: (1) 鍵盤を押している間ずっと鳴り続ける
;                 (2) 倍音がたくさん入ったギザギザの波で、強く吹くほど明るくなる
;                 (3) ビブラートで音程がわずかに揺れる
instr 2
  icps cpsmidi
  ivel veloc 0, 1
  inote notnum
  iamp = 0.18 * (0.4 + 0.6*ivel)

  ; (1) 息の強さ: 0.04秒で立ち上がり、押している間は一定、離すと0.12秒で消える
  kenv linsegr 0, 0.04, 1, 0.1, 0.85, 0.12, 0

  ; (3) ビブラート: 最初の0.3秒は揺らさず、そのあと 5.5Hz で ±0.4% 揺らす
  kvdepth linseg 0, 0.3, 0, 0.4, 0.004
  kvib    poscil kvdepth, 5.5
  ; 吹き始めは少し低い音程から正しい音程へずり上がる
  kscoop  expseg 0.97, 0.05, 1
  kfreq = icps * kscoop * (1 + kvib)

  ; (2) のこぎり波 = 倍音を全部ふくむ波。フィルタで高い倍音の量を決める
  asaw  vco2 1, kfreq                       ; 波の形の既定はのこぎり波
  kcut  = icps * (1.5 + 7 * kenv * ivel)     ; 強いほど・吹いている最中ほど明るい
  asig  moogladder asaw, kcut, 0.2

  asig = asig * kenv * iamp
  ipan = 0.6                                ; 少し右寄り
  aL = asig * sqrt(1 - ipan)
  aR = asig * sqrt(ipan)
  outs aL, aR
  gaRevL += aL * 0.3
  gaRevR += aR * 0.3
endin

; ---- バイオリンっぽい楽器 ----
; トランペットとの違い: (1) 弓でこするので立ち上がりがゆっくり
;                       (2) 弓が擦れる「シャー」という雑音が混ざる
;                       (3) 木の胴体が特定の高さ(約290Hz・1000Hz・2800Hz)を響かせる
;                       (4) ビブラートが深め
instr 3
  icps cpsmidi
  ivel veloc 0, 1
  inote notnum
  iamp = 0.20 * (0.4 + 0.6*ivel)

  ; (1) 0.08秒かけて弓が弦をつかみ、押している間は鳴り続け、離すと0.2秒で消える
  kenv linsegr 0, 0.08, 1, 0.2, 0.9, 0.2, 0

  ; (4) ビブラート: 0.2秒後から深くなり、速さも少し揺らぐ
  kvdepth linseg 0, 0.2, 0, 0.5, 0.006
  kvrate  randi 0.6, 2
  kvib    poscil kvdepth, 5.8 + kvrate
  kfreq = icps * (1 + kvib)

  ; 弓でこすった弦は、のこぎり波に近い形で振動する
  asaw  vco2 1, kfreq
  ; (2) 弓の擦れる雑音
  anoise noise 0.03, 0
  asrc = asaw + anoise

  ; (3) 胴体の響き: 3つの高さだけを通すフィルタ(butbp)を足し合わせる
  ab1 butbp asrc, 290, 90
  ab2 butbp asrc, 1000, 350
  ab3 butbp asrc, 2800, 900
  abody = asrc*0.25 + ab1*1.6 + ab2*1.2 + ab3*0.9
  asig  butlp abody, 7000                 ; 高すぎる成分は落とす

  asig = asig * kenv * iamp
  ipan = 0.4                              ; 少し左寄り
  aL = asig * sqrt(1 - ipan)
  aR = asig * sqrt(ipan)
  outs aL, aR
  gaRevL += aL * 0.35
  gaRevR += aR * 0.35
endin

; ---- 残響 (ホールっぽさ) ----
instr 99
  aL, aR reverbsc gaRevL, gaRevR, 0.85, 9000
  outs aL, aR
  clear gaRevL, gaRevR
endin
</CsInstruments>

<CsScore>
i 99 0 156   ; 残響を曲の長さ(150秒)+余韻ぶん動かしておく
</CsScore>
</CsoundSynthesizer>
