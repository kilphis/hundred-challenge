# cheer — ばんざい(接頭辞 `cheer`)

- 作る: `anims/cheer.toml`(+ `patches/cheer_*.txt`)。両手を上へ上げて喜び、軽く跳ねる 4 コマのループ
- 上へ `grow = [0, 10, 0, 0]` 程度。跳ねるときだけ `air = true`(足は地面から 2px まで)。髪先は遅れて 1px

- 手本: `pix/anims/walk.toml` と `pix/walk_gen.py`、`pix/anims/push.toml` と `pix/push_gen.py`(patches を文字の絵で描く、生成スクリプトを `pix/cheer_gen.py` に置く、の形)。`night/common.md` の決まりに従う
- 両手を出したポーズ・チャームなし。右向き斜めの 34×96・12 色。腰・髪・ヘッドホンの形は元の絵(`pix/base.txt`)から外れない
