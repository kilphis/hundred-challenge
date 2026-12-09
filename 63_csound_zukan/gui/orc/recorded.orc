; ---- 録音の楽器(サウンドフォント) ----
; ここだけは Csound が音を計算しない。録音された音を、鍵盤の高さに合わせて再生する。
; 音源は Csound に同梱の sf_GMbank.sf2(General MIDI の音色一式、Public Domain)。
; ブラウザでは app.js が samples/ から読み込み、Csound の中の仮想ファイルに書き込んでから使う。

giSF sfload "sf_GMbank.sf2"
giSfGain = 3/32768   ; sfplay3 は 16bit の目盛り(±32768)で出すので、0dbfs=1 に合わせて割る

; sfpreset 番号, バンク, 音源, 名札  … GM の「何番の音色」を、名札(0, 1, 2 …)で呼べるようにする
; バンク 128 はドラムキット(鍵盤ごとに違う打楽器)
giShakuhachi  sfpreset  77,   0, giSF, 0
giShamisen    sfpreset 106,   0, giSF, 1
giKoto        sfpreset 107,   0, giSF, 2
giTaishoKoto  sfpreset 107,   8, giSF, 3
giTaiko       sfpreset 116,   0, giSF, 4
giWoodBlock   sfpreset 115,   0, giSF, 5
giFlute       sfpreset  73,   0, giSF, 6
giWhistle     sfpreset  78,   0, giSF, 7
giNylon       sfpreset  24,   0, giSF, 8
giClean       sfpreset  27,   0, giSF, 9
giOverdrive   sfpreset  29,   0, giSF, 10
giDistortion  sfpreset  30,   0, giSF, 11
giFingered    sfpreset  33,   0, giSF, 12
giPicked      sfpreset  34,   0, giSF, 13
giFretless    sfpreset  35,   0, giSF, 14
giSlap        sfpreset  36,   0, giSF, 15
giKitStd      sfpreset   0, 128, giSF, 16
giKitPower    sfpreset  16, 128, giSF, 17
giKit808      sfpreset  25, 128, giSF, 18
giKitBrush    sfpreset  40, 128, giSF, 19

; 1音ぶんを再生する自作の命令。どの録音の楽器もこれを使う
opcode SfNote, aa, iii
  ipre, ihz, iamp xin
  inote  = round(12 * log2(ihz / 440) + 69)        ; 周波数 → MIDI の音番号(音源は音番号で録音を選ぶ)
  ivel   = int(20 + 107 * iamp)                    ; 強さ → ベロシティ(強く弾いた録音に切り替わる音色もある)
  aL, aR sfplay3 ivel, inote, giSfGain, 1, ipre, 0, 0, 1
  xout aL, aR
endop

; どの楽器も同じ形: 録音を鳴らす → 明るさのフィルタ → 離したあとの余韻
instr 110 ; Shakuhachi: 尺八(GM の 77 番)
  aL, aR SfNote giShakuhachi, p4, p5
  kcut   chnget "110_p1"                           ; 明るさ(低域通過フィルタの周波数)
  kenv   linsegr 1, 1, 1, chnget:i("110_p2"), 0    ; 離したあとの余韻
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 111 ; Shamisen: 三味線(GM の 106 番)
  aL, aR SfNote giShamisen, p4, p5
  kcut   chnget "111_p1"
  kenv   linsegr 1, 1, 1, chnget:i("111_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 112 ; Koto: 琴(GM の 107 番)
  aL, aR SfNote giKoto, p4, p5
  kcut   chnget "112_p1"
  kenv   linsegr 1, 1, 1, chnget:i("112_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 113 ; TaishoKoto: 大正琴(GM の 107 番の バンク 8 = 別バージョン)
  aL, aR SfNote giTaishoKoto, p4, p5
  kcut   chnget "113_p1"
  kenv   linsegr 1, 1, 1, chnget:i("113_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 114 ; Taiko: 和太鼓(GM の 116 番)
  aL, aR SfNote giTaiko, p4, p5
  kcut   chnget "114_p1"
  kenv   linsegr 1, 1, 1, chnget:i("114_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 115 ; WoodBlock: 木の箱を叩く。拍子木にいちばん近い音(GM の 115 番)
  aL, aR SfNote giWoodBlock, p4, p5
  kcut   chnget "115_p1"
  kenv   linsegr 1, 1, 1, chnget:i("115_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 116 ; Flute: フルート(GM の 73 番)
  aL, aR SfNote giFlute, p4, p5
  kcut   chnget "116_p1"
  kenv   linsegr 1, 1, 1, chnget:i("116_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 117 ; Whistle: 口笛のような笛。篠笛に近い高く細い音(GM の 78 番)
  aL, aR SfNote giWhistle, p4, p5
  kcut   chnget "117_p1"
  kenv   linsegr 1, 1, 1, chnget:i("117_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 118 ; Nylon: ナイロン弦のギター(GM の 24 番)
  aL, aR SfNote giNylon, p4, p5
  kcut   chnget "118_p1"
  kenv   linsegr 1, 1, 1, chnget:i("118_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 119 ; Clean: 歪ませないエレキギター(GM の 27 番)
  aL, aR SfNote giClean, p4, p5
  kcut   chnget "119_p1"
  kenv   linsegr 1, 1, 1, chnget:i("119_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 120 ; Overdrive: 少し歪ませたエレキギター(GM の 29 番)
  aL, aR SfNote giOverdrive, p4, p5
  kcut   chnget "120_p1"
  kenv   linsegr 1, 1, 1, chnget:i("120_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 121 ; Distortion: 強く歪ませたエレキギター(GM の 30 番)
  aL, aR SfNote giDistortion, p4, p5
  kcut   chnget "121_p1"
  kenv   linsegr 1, 1, 1, chnget:i("121_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 122 ; Fingered: 指で弾くエレキベース(GM の 33 番)
  aL, aR SfNote giFingered, p4, p5
  kcut   chnget "122_p1"
  kenv   linsegr 1, 1, 1, chnget:i("122_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 123 ; Picked: ピックで弾くエレキベース(GM の 34 番)
  aL, aR SfNote giPicked, p4, p5
  kcut   chnget "123_p1"
  kenv   linsegr 1, 1, 1, chnget:i("123_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 124 ; Fretless: フレットの無いベース(GM の 35 番)
  aL, aR SfNote giFretless, p4, p5
  kcut   chnget "124_p1"
  kenv   linsegr 1, 1, 1, chnget:i("124_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 125 ; Slap: 親指で叩き、指で引っぱるベース(GM の 36 番)
  aL, aR SfNote giSlap, p4, p5
  kcut   chnget "125_p1"
  kenv   linsegr 1, 1, 1, chnget:i("125_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 126 ; KitStd: ドラムキット(スタンダード)。鍵盤ごとに違う打楽器(バンク 128 の 0 番)
  aL, aR SfNote giKitStd, p4, p5
  kcut   chnget "126_p1"
  kenv   linsegr 1, 1, 1, chnget:i("126_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 127 ; KitPower: ドラムキット(パワー)。太く響くロック向け(バンク 128 の 16 番)
  aL, aR SfNote giKitPower, p4, p5
  kcut   chnget "127_p1"
  kenv   linsegr 1, 1, 1, chnget:i("127_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 128 ; Kit808: ドラムキット(TR-808)。昔のリズムマシンの電子音(バンク 128 の 25 番)
  aL, aR SfNote giKit808, p4, p5
  kcut   chnget "128_p1"
  kenv   linsegr 1, 1, 1, chnget:i("128_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin

instr 129 ; KitBrush: ドラムキット(ブラシ)。スネアをブラシでこする(バンク 128 の 40 番)
  aL, aR SfNote giKitBrush, p4, p5
  kcut   chnget "129_p1"
  kenv   linsegr 1, 1, 1, chnget:i("129_p2"), 0
  Out2 butlp(aL, kcut) * kenv, butlp(aR, kcut) * kenv
endin
