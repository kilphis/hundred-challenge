# drink — マグカップで飲む(接頭辞 `drink`)

- 作る: `anims/drink.toml`(+ `patches/drink_*.txt`)。両手でマグカップ(白 `b` と影 `8`、中のコーヒーは `d` か茶系が無ければ `3`。5〜6 ドット角)を持ち、口元へ上げて傾け、下ろす 6 コマ
- カップは patch に描く。顔は変えず目を軽く伏せる(まぶたを 1 行下げる)程度。湯気は描かない(エフェクト側で)

- 手本: `pix/anims/walk.toml` と `pix/walk_gen.py`、`pix/anims/push.toml` と `pix/push_gen.py`(patches を文字の絵で描く、生成スクリプトを `pix/drink_gen.py` に置く、の形)。`night/common.md` の決まりに従う
- 両手を出したポーズ・チャームなし。右向き斜めの 34×96・12 色。腰・髪・ヘッドホンの形は元の絵(`pix/base.txt`)から外れない
