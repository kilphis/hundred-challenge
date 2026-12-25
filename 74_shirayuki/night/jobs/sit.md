# sit — 座る(接頭辞 `sit`)

- 作る: `anims/sit.toml`(+ `patches/sit_*.txt`)。椅子の上で座っている姿勢(椅子は描かない。腰の下は何も無くてよい)。膝を曲げて前へ、足を床に。軽い呼吸と足先のぶらぶらで 4〜6 コマのループ
- 座るので腰の高さが下がる。腰から下の絵は文字の絵で描き直す。接地の検査は外してよい(理由を toml に書く)

- 手本: `pix/anims/walk.toml` と `pix/walk_gen.py`、`pix/anims/push.toml` と `pix/push_gen.py`(patches を文字の絵で描く、生成スクリプトを `pix/sit_gen.py` に置く、の形)。`night/common.md` の決まりに従う
- 両手を出したポーズ・チャームなし。右向き斜めの 34×96・12 色。腰・髪・ヘッドホンの形は元の絵(`pix/base.txt`)から外れない
