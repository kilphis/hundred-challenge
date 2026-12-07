; ---- 息で鳴らす ----

instr 30 ; wgflute: 歌口に当たった息の流れ(ジェット)が管の中の空気を揺らす
  kjet  chnget "30_p1"                              ; 息の当て方(ジェットの遅れ)
  kng   chnget "30_p2"                              ; 息の雑音
  kvib  chnget "30_p3"                              ; ビブラートの深さ
  kenv  linsegr 0, 0.06, 1, 0.15, 0
  a1    wgflute p5 * 0.5 * kenv, p4, kjet, 0.1, 0.1, kng, 5, kvib, giSine, 40
  Out a1
endin

instr 31 ; wgclar: リード(薄い板)が開いたり閉じたりして息を区切る
  kstf  chnget "31_p1"                              ; リードの硬さ(マイナスの値)
  kng   chnget "31_p2"
  kvib  chnget "31_p3"
  kenv  linsegr 0, 0.05, 1, 0.15, 0
  a1    wgclar p5 * 2 * kenv, p4, kstf, 0.1, 0.1, kng, 5.7, kvib, giSine, 40
  Out a1
endin

instr 32 ; wgbrass: 唇が振動して管を鳴らす
  ktens chnget "32_p1"                              ; 唇の張り
  kvib  chnget "32_p2"
  kenv  linsegr 0, 0.05, 1, 0.15, 0
  a1    wgbrass p5 * 2.5 * kenv, p4, ktens, 0.1, 5.5, kvib, giSine, 40
  Out a1
endin

instr 33 ; fmpercfl: FM(周波数変調)で作る、打つように始まるフルート
  kc1  chnget "33_p1"                               ; 変調の深さ
  kc2  chnget "33_p2"                               ; 2つの変調器の混ぜ具合
  kvib chnget "33_p3"
  kenv linsegr 0, 0.01, 1, 0.2, 0
  a1   fmpercfl p5 * 0.5 * kenv, p4, kc1, kc2, kvib, 5.5
  Out a1
endin
