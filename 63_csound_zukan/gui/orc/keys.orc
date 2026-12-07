; ---- 鍵盤・電気の楽器 ----

instr 40 ; fmrhode: 電気ピアノ(金属の棒を叩き、それをピックアップで拾う)を FM で
  kc1  chnget "40_p1"                               ; 変調の深さ(叩いた瞬間の金属っぽさ)
  kc2  chnget "40_p2"                               ; 2つの変調器の混ぜ具合
  kvib chnget "40_p3"                               ; トレモロの深さ
  kdc  linsegr 1, 1, 1, 0.3, 0
  a1   fmrhode p5 * 0.4, p4, kc1, kc2, kvib, 4, giSine, giSine, giSine, giBlnk, giSine
  Out a1 * kdc
endin

instr 41 ; fmwurlie: もう一つの電気ピアノ(金属の板)を FM で
  kc1  chnget "41_p1"
  kc2  chnget "41_p2"
  kvib chnget "41_p3"
  kdc  linsegr 1, 1, 1, 0.3, 0
  a1   fmwurlie p5 * 0.4, p4, kc1, kc2, kvib, 6, giSine, giSine, giSine, giBlnk, giSine
  Out a1 * kdc
endin

instr 42 ; fmb3: 電気オルガン(回る歯車がピックアップの前を通る)を FM で
  kc1  chnget "42_p1"
  kc2  chnget "42_p2"
  kvib chnget "42_p3"
  kenv linsegr 0, 0.01, 1, 0.1, 0
  a1   fmb3 p5 * 0.3 * kenv, p4, kc1, kc2, kvib, 6
  Out a1
endin

instr 43 ; moog: アナログシンセ。パルス波を、共振する低域通過フィルタに通す
  kq   chnget "43_p1"                               ; フィルタの共振(クセの強さ)
  krt  chnget "43_p2"                               ; フィルタが閉じていく速さ
  kvib chnget "43_p3"
  kenv linsegr 0, 0.01, 1, 0.15, 0
  a1   moog p5 * 0.05 * kenv, p4, kq, krt, 5, kvib, giPluck, giImp20, giSine
  Out a1
endin

instr 44 ; prepiano: ピアノの弦を、硬さ・ずれまで含めて物理的に計算する(3本の弦を1つのハンマーで)
  iD   = chnget:i("44_p1")                          ; 3本の弦のずれ(セント)
  iK   = chnget:i("44_p2")                          ; 弦の硬さ(音程の伸び)
  ipos = chnget:i("44_p3")                          ; 叩く位置
  aL, aR prepiano p4, 3, iD, iK, 3, 0.002, 2, 2, 1, 5000, -0.01, ipos, 10 + 40 * p5, 0, 0.1
  kdc  linsegr 1, 1, 1, 0.1, 0
  Out2 aL * kdc * 2.5, aR * kdc * 2.5
endin
