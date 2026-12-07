; ---- 弦をはじく・こする ----

instr 10 ; pluck: 雑音を入れた短い輪を回し続け、回るたびに平均して角を丸める(Karplus-Strong)
  istr = chnget:i("10_p1")                          ; 引き伸ばし: 大きいほど高い倍音が長く残る
  a1   pluck p5 * 0.7, p4, p4, 0, 2, istr        ; 0 = 最初は雑音, 2 = 引き伸ばし平均
  kdc  linsegr 1, 1, 1, 0.08, 0
  Out a1 * kdc
endin

instr 11 ; pluck の太鼓モード: 平均するときに符号をときどき反転させ、音程感を崩す
  irough = chnget:i("11_p1")                        ; 粗さ: 0 で弦に近く、1 で雑音の太鼓
  a1   pluck p5 * 0.7, p4, p4, 0, 3, irough
  kdc  linsegr 1, 1, 1, 0.08, 0
  Out a1 * kdc
endin

instr 12 ; repluck: 弦を「はじく位置」と「音を拾う位置」を分けた導波管(waveguide)
  iplk  = chnget:i("12_p1")                         ; はじく位置(弦の端からの割合)
  kpick chnget "12_p2"                              ; 拾う位置
  krefl chnget "12_p3"                              ; 端での反射: 1 に近いほど長く響く
  aex   noise 1, 0
  aex   *= linseg:a(1, 0.004, 0)                 ; 4ms だけの雑音ではじく
  a1    repluck iplk, p5 * 0.5, p4, kpick, krefl, aex
  kdc   linsegr 1, 1, 1, 0.08, 0
  Out a1 * kdc
endin

instr 13 ; wgpluck2: 端で反射する弦。はじいた形がそのまま弦の初期形になる
  iplk  = chnget:i("13_p1")
  kpick chnget "13_p2"
  krefl chnget "13_p3"
  a1    wgpluck2 iplk, p5 * 0.6, p4, kpick, krefl
  kdc   linsegr 1, 1, 1, 0.08, 0
  Out a1 * kdc
endin

instr 14 ; wgpluck: 弦の上を波が往復し、ダンパーとフィルタで高い音から消えていく
  kpick chnget "14_p1"                              ; 拾う位置
  idamp = chnget:i("14_p2")                         ; 減衰の強さ
  ifilt = chnget:i("14_p3")                         ; 明るさ(フィルタの周波数)
  aex   noise 1, 0
  aex   *= linseg:a(1, 0.003, 0)
  a1    wgpluck p4, p5 * 0.35, kpick, 0, idamp, ifilt, aex
  kdc   linsegr 1, 1, 1, 0.08, 0
  Out a1 * kdc
endin

instr 15 ; mandol: 少しずらした2本の弦 + 胴の大きさ
  kpluck chnget "15_p1"                             ; はじく位置
  kdet   chnget "15_p2"                             ; 2本の弦のずれ(1 でぴったり)
  ksize  chnget "15_p3"                             ; 胴の大きさ
  a1     mandol p5 * 1.5, p4, kpluck, kdet, 0.99, ksize, giPluck, 40
  kdc    linsegr 1, 1, 1, 0.08, 0
  Out a1 * kdc
endin

instr 20 ; wgbow: 弓でこする弦。弓が弦を引っかけては滑る、をくり返す
  kpres chnget "20_p1"                              ; 弓の圧力
  krat  chnget "20_p2"                              ; 弓の位置(駒からの割合)
  kvib  chnget "20_p3"                              ; ビブラートの深さ
  kenv  linsegr 0, 0.08, 1, 0.25, 0
  a1    wgbow p5 * 0.5 * kenv, p4, kpres, krat, 5.5, kvib, giSine, 40
  Out a1
endin

instr 21 ; wgbowedbar: 弓でこする金属の棒(弦ではなく棒の振動)
  kpos  chnget "21_p1"                              ; 弓の位置
  kbp   chnget "21_p2"                              ; 弓の圧力
  kgain chnget "21_p3"                              ; 響きの残り方
  kenv  linsegr 0, 0.05, 1, 0.4, 0
  a1    wgbowedbar p5 * 0.6 * kenv, p4, kpos, kbp, kgain
  Out a1
endin
