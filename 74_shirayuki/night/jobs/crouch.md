# crouch — しゃがみ待機(接頭辞 `crouch`)

- 作る: `anims/crouch.toml`(+ `patches/crouch_*.txt`)。膝を深く曲げてしゃがんだままの待機 4 コマのループ(呼吸で 1px)
- 脚は文字の絵で描く(膝を前に出す)。腕は膝に置くか前へ。足の裏は地面の行

- 手本: `pix/anims/walk.toml` と `pix/walk_gen.py`、`pix/anims/push.toml` と `pix/push_gen.py`(patches を文字の絵で描く、生成スクリプトを `pix/crouch_gen.py` に置く、の形)。`night/common.md` の決まりに従う
- 両手を出したポーズ・チャームなし。右向き斜めの 34×96・12 色。腰・髪・ヘッドホンの形は元の絵(`pix/base.txt`)から外れない
