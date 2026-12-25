# pickup — しゃがんで拾う(接頭辞 `pickup`)

- 作る: `anims/pickup.toml`(+ `patches/pickup_*.txt`)。膝を曲げてしゃがみ、右手を足元へ伸ばし、持ち上げて立つ 6 コマ(1 回きり)。拾う物は描かない
- しゃがみで胴が大きく下がるので、1 コマの差は 2px までに分けて数コマで下げる(体の検査は 2 に上げてよい、理由を toml に)。足の裏は地面の行

- 手本: `pix/anims/walk.toml` と `pix/walk_gen.py`、`pix/anims/push.toml` と `pix/push_gen.py`(patches を文字の絵で描く、生成スクリプトを `pix/pickup_gen.py` に置く、の形)。`night/common.md` の決まりに従う
- 両手を出したポーズ・チャームなし。右向き斜めの 34×96・12 色。腰・髪・ヘッドホンの形は元の絵(`pix/base.txt`)から外れない
