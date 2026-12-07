; ---- 叩く(音程あり) ----

instr 50 ; marimba: 木の板をマレットで叩く。板の倍音の比が決まっている
  ihrd = chnget:i("50_p1")                          ; マレットの硬さ
  ipos = chnget:i("50_p2")                          ; 叩く位置(板の端からの割合)
  idbl = chnget:i("50_p3")                          ; 二度打ちの割合(%)
  a1   marimba p5 * 0.6, p4, ihrd, ipos, giStrike, 6, 0.0, giSine, 0.1, idbl, 0
  kdc  linsegr 1, 1, 1, 0.1, 0
  Out a1 * kdc
endin

instr 51 ; vibes: 金属の板。下の筒の蓋が回って音量が揺れる(トレモロ)
  ihrd = chnget:i("51_p1")
  ipos = chnget:i("51_p2")
  ktr  chnget "51_p3"                               ; トレモロの深さ
  a1   vibes p5 * 0.6, p4, ihrd, ipos, giStrike, 4.5, ktr, giSine, 0.1
  kdc  linsegr 1, 1, 1, 0.1, 0
  Out a1 * kdc
endin

instr 52 ; gogobel: 金属の鐘(カウベルのような)
  ihrd = chnget:i("52_p1")
  ipos = chnget:i("52_p2")
  a1   gogobel p5 * 0.6, p4, ihrd, ipos, giStrike, 6, 0, giSine
  kdc  linsegr 1, 1, 1, 0.1, 0
  Out a1 * kdc
endin

instr 53 ; fmbell: FM で作る鐘。倍音が整数倍からずれているので金属に聞こえる
  kc1  chnget "53_p1"
  kc2  chnget "53_p2"
  a1   fmbell p5 * 0.4, p4, kc1, kc2, 0.005, 4
  kdc  linsegr 1, 1, 1, 0.3, 0
  Out a1 * kdc
endin

instr 54 ; fmmetal: FM で作る、歪んだ金属っぽい音(heavy metal)
  kc1  chnget "54_p1"
  kc2  chnget "54_p2"
  kdc  linsegr 1, 1, 1, 0.2, 0
  a1   fmmetal p5 * 0.3, p4, kc1, kc2, 0.005, 5, giSine, giTwo, giTwo, giSine, giSine
  Out a1 * kdc
endin

instr 55 ; barmodel: 金属の棒の振動を、棒の運動方程式から直接計算する(音程は棒の硬さ K で決まる)
  ipos = chnget:i("55_p1")                          ; 叩く位置
  iwid = chnget:i("55_p2")                          ; 叩くものの幅
  iK   = p4 / 98                                 ; 鍵盤の高さ → 棒の硬さ(だいたいの換算)
  a1   barmodel 3, 3, iK, 0.001, 0, 4, ipos, 300 + 1500 * p5, iwid
  kdc  linsegr 1, 1, 1, 0.1, 0
  a1   dcblock2 a1                               ; 0 からずれた分(直流)を取る
  Out a1 * kdc * 2.5
endin

; ---- 声 ----

instr 60 ; fmvoice: FM で作る歌声。母音は FM の比と強さの表で切り替わる
  kvow chnget "60_p1"                               ; 母音(0〜64 で a→e→i→o→u あたりを動く)
  ktlt chnget "60_p2"                               ; 声の明るさ
  kvib chnget "60_p3"
  kenv linsegr 0, 0.08, 1, 0.2, 0
  a1   fmvoice p5 * 0.5 * kenv, p4, kvow, ktlt, kvib, 5.5
  Out a1
endin

instr 61 ; voice: 声帯のパルスを、口の形(フォルマント)のフィルタに通す
  kph  chnget "61_p1"                               ; 音素(0〜16 の番号)
  kfm  chnget "61_p2"                               ; フォルマントの強さ
  kvib chnget "61_p3"
  kenv linsegr 0, 0.08, 1, 0.2, 0
  a1   voice p5 * 0.6 * kenv, p4, int(kph), kfm, 5.5, kvib, giImp20, giSine
  Out a1
endin
