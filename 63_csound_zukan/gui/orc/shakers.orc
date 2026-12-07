; ---- 振る・こする(粒がぶつかる音) ----
; どれも Perry Cook の「粒の衝突をさいころで決める」モデル(PhISEM)。
; 粒の数・減衰・振る強さを変えられる。つまみを 0 にするとその命令の既定値になる。
; 鍵盤の高さは、共鳴する周波数を持つ命令にだけ効く(鍵盤の音の4倍を共鳴の中心にする)

instr 70 ; shaker: 豆の入った入れ物を振る
  kbeans chnget "70_p1"                             ; 豆の数
  ktimes chnget "70_p2"                             ; 振る回数
  a1  shaker p5 * 0.5, p4 * 4, kbeans, 0.999, ktimes
  Out a1
endin

instr 71 ; bamboo: 竹の筒どうしがぶつかる
  a1  bamboo p5 * 0.5, 0.01, chnget:i("71_p1"), chnget:i("71_p2"), chnget:i("71_p3"), p4 * 4
  Out a1
endin

instr 72 ; cabasa: 金属の玉の鎖を筒にこすりつける
  a1  cabasa p5 * 0.5, 0.01, chnget:i("72_p1"), chnget:i("72_p2"), chnget:i("72_p3")
  Out a1
endin

instr 73 ; crunch: 何かを踏みつぶす音
  a1  crunch p5 * 0.5, 0.01, chnget:i("73_p1"), chnget:i("73_p2"), chnget:i("73_p3")
  Out a1
endin

instr 74 ; dripwater: 水がしたたる
  a1  dripwater p5 * 5, 0.01, chnget:i("74_p1"), chnget:i("74_p2"), chnget:i("74_p3"), p4 * 4
  Out a1
endin

instr 75 ; guiro: 溝を棒でこする
  a1  guiro p5 * 0.5, 0.01, chnget:i("75_p1"), chnget:i("75_p2"), chnget:i("75_p3"), p4 * 4
  Out a1
endin

instr 76 ; sandpaper: 紙やすりをこする
  a1  sandpaper p5 * 0.5, 0.01, 0, chnget:i("76_p1")   ; 粒の数は既定のまま
  Out a1
endin

instr 77 ; sekere: ひょうたんに網の玉を巻いた楽器
  a1  sekere p5 * 0.5, 0.01, chnget:i("77_p1"), chnget:i("77_p2"), chnget:i("77_p3")
  Out a1
endin

instr 78 ; sleighbells: そりの鈴
  a1  sleighbells p5 * 0.5, 0.01, chnget:i("78_p1"), chnget:i("78_p2"), chnget:i("78_p3"), p4 * 4
  Out a1
endin

instr 79 ; tambourine: タンバリン
  a1  tambourine p5 * 0.5, 0.01, chnget:i("79_p1"), chnget:i("79_p2"), chnget:i("79_p3"), p4 * 4
  Out a1
endin
