# jump — ジャンプ(接頭辞 `jump`)

- 作る: `anims/jump.toml`(+ `patches/jump_*.txt`)。しゃがむ → 踏み切る → 上昇 → 頂点 → 下降 → 着地直前、の 7〜8 コマ(1 回きり。ループしない)
- 空中のコマには `air = true`。頂点で腕を上げ、膝を軽く曲げる。上へ `grow = [0, 8, 0, 0]` 程度の余白(頭上の空き)を足す。髪先とヘッドホンの紐は体より 1 コマ遅れて 1px
- 踏み切りの前のしゃがみは 2〜3 ドット沈むだけ(胴 1px ずつ)。着地直前は足先を下へ伸ばす

- 手本: `pix/anims/walk.toml` と `pix/walk_gen.py`、`pix/anims/push.toml` と `pix/push_gen.py`(patches を文字の絵で描く、生成スクリプトを `pix/jump_gen.py` に置く、の形)。`night/common.md` の決まりに従う
- 両手を出したポーズ・チャームなし。右向き斜めの 34×96・12 色。腰・髪・ヘッドホンの形は元の絵(`pix/base.txt`)から外れない
