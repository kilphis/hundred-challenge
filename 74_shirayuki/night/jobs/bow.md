# bow — お辞儀(接頭辞 `bow`)

- 作る: `anims/bow.toml`(+ `patches/bow_*.txt`)。上体を前(右)へ傾けて止め、戻る 6 コマ(1 回きり)
- 傾きは 1 コマにつき数ドット。頭が低くなるぶん腰から上を斜めに描き直す。髪先は遅れて垂れる。足は動かさない(地面の行)

- 手本: `pix/anims/walk.toml` と `pix/walk_gen.py`、`pix/anims/push.toml` と `pix/push_gen.py`(patches を文字の絵で描く、生成スクリプトを `pix/bow_gen.py` に置く、の形)。`night/common.md` の決まりに従う
- 両手を出したポーズ・チャームなし。右向き斜めの 34×96・12 色。腰・髪・ヘッドホンの形は元の絵(`pix/base.txt`)から外れない
