# hurt — のけぞる(ダメージ)(接頭辞 `hurt`)

- 作る: `anims/hurt.toml`(+ `patches/hurt_*.txt`)。後ろ(左)へのけぞり、体勢を崩し、立ち直る 4 コマ(1 回きり)
- 顔は目を強く閉じ、口を食いしばる線(face_strain の絵を参考にしてよい)。のけぞりは上半身を左へ 1 コマ 2px ずつ。足は踏ん張り(接地のまま)

- 手本: `pix/anims/walk.toml` と `pix/walk_gen.py`、`pix/anims/push.toml` と `pix/push_gen.py`(patches を文字の絵で描く、生成スクリプトを `pix/hurt_gen.py` に置く、の形)。`night/common.md` の決まりに従う
- 両手を出したポーズ・チャームなし。右向き斜めの 34×96・12 色。腰・髪・ヘッドホンの形は元の絵(`pix/base.txt`)から外れない
