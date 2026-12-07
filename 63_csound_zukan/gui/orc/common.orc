; ---- どの楽器でも使う土台 ----
; 楽器(instr)の約束:
;   p4 = 周波数(Hz)  p5 = 強さ(0〜1)
;   つまみの値は チャンネル "<instr番号>_p1" "_p2" "_p3" で受け取る(画面のスライダーが書き込む)
;   楽器ごとに名前を分けるのは、前の楽器の音が鳴り残っているあいだに別の楽器のつまみを書き込んでも混ざらないように
;   鍵盤を押している間だけ鳴る楽器は p3 = -1(止めるまで鳴る)で呼ばれ、離すと止められる
sr     = 48000
ksmps  = 64
nchnls = 2
0dbfs  = 1

chn_k "rev", 1
chnset 0.25, "rev"

; ---- 波形の表(table) ----
; いくつかの命令は、本来 STK という楽器ライブラリの「録音した波形ファイル」を読む。
; そのファイルは手元に無いので、近い形の波形を計算で作って代わりにする。
giSine   ftgen 0, 0, 8192, 10, 1                     ; サイン波
giImp20  ftgen 0, 0, 1024, 11, 20, 1, 1               ; 倍音20本の細いパルス(impuls20 の代わり)
giTwo    ftgen 0, 0, 1024, 10, 1, 0, 0, 0, 0, 0, 0.7  ; 山が2つの波(twopeaks の代わり)
giBlnk   ftgen 0, 0, 1024, -2, 0                     ; サインの半分を消した波(fwavblnk の代わり)
giStrike ftgen 0, 0, 512, -2, 0                      ; 棒で叩いた瞬間の音(marmstk1 の代わり)
giPluck  ftgen 0, 0, 2048, -2, 0                     ; 弦をはじいた瞬間の音(mandpluk の代わり)

ii = 0
while ii < 1024 do
  tableiw (ii < 512 ? sin(ii * 2 * $M_PI / 512) : 0), ii, giBlnk
  ii += 1
od
ii = 0
while ii < 512 do
  tableiw random:i(-1, 1) * exp(-ii / 40), ii, giStrike    ; すぐ消える雑音
  ii += 1
od
ii = 0
while ii < 2048 do
  tableiw random:i(-1, 1) * exp(-ii / 300), ii, giPluck    ; 少し長めに残る雑音
  ii += 1
od

; ---- 出口: どの楽器もここを通して、まとめ役(instr 1000)へ送る ----
gaDryL init 0
gaDryR init 0
gaRevL init 0
gaRevR init 0

opcode Out2, 0, aa
  aL, aR xin
  krev chnget "rev"
  gaDryL += aL
  gaDryR += aR
  gaRevL += aL * krev
  gaRevR += aR * krev
endop

opcode Out, 0, a
  asig xin
  Out2 asig, asig
endop

; まとめ役: ずっと鳴りっぱなし。番号を楽器より大きくして、毎回すべての楽器のあとに計算させる。残響を付け、最後に tanh でやわらかく頭を抑える(耳を守る)
instr 1000
  aL, aR reverbsc gaRevL, gaRevR, 0.82, 9000
  outs tanh(gaDryL + aL), tanh(gaDryR + aR)
  clear gaDryL, gaDryR, gaRevL, gaRevR
endin
schedule 1000, 0, -1
