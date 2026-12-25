# land — 着地(接頭辞 `land`)

- 作る: `anims/land.toml`(+ `patches/land_*.txt`)。着地して膝を曲げて沈み、立ち姿に戻る 5 コマ(1 回きり)
- 最初のコマは足を伸ばして接地、次に膝を曲げて胴を 2〜3px 沈める(隣のコマとの差は 1px ずつに分ける)、そこから戻す。髪先は 1 コマ遅れる。足の裏は全コマで地面の行

- 手本: `pix/anims/walk.toml` と `pix/walk_gen.py`、`pix/anims/push.toml` と `pix/push_gen.py`(patches を文字の絵で描く、生成スクリプトを `pix/land_gen.py` に置く、の形)。`night/common.md` の決まりに従う
- 両手を出したポーズ・チャームなし。右向き斜めの 34×96・12 色。腰・髪・ヘッドホンの形は元の絵(`pix/base.txt`)から外れない
