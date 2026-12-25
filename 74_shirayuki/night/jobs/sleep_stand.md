# sleep_stand — 立ったまま居眠り(接頭辞 `sleep_stand`)

- 作る: `anims/sleep_stand.toml`(+ `patches/sleep_stand_*.txt`)。目を閉じ(半目より閉じ気味に)、頭がこくりと前へ沈み、はっと戻る 6 コマのループ
- 頭を前へ傾けるのは上半身を 1px ずつ。体の検査は既定(1px)のまま通す。顔は目を閉じた線に描き替える

- 手本: `pix/anims/walk.toml` と `pix/walk_gen.py`、`pix/anims/push.toml` と `pix/push_gen.py`(patches を文字の絵で描く、生成スクリプトを `pix/sleep_stand_gen.py` に置く、の形)。`night/common.md` の決まりに従う
- 両手を出したポーズ・チャームなし。右向き斜めの 34×96・12 色。腰・髪・ヘッドホンの形は元の絵(`pix/base.txt`)から外れない
