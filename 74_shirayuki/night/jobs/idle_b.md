# idle_b — 待機の別バージョン(見回す)(接頭辞 `idle_b`)

- 作る: `anims/idle_b.toml`(+ 必要なら `patches/idle_b_*.txt`)。立ったまま視線を右 → 正面 → 手前へ動かす 6 コマのループ。`anims/idle.toml` の呼吸(胸 1px)を受け継ぐ
- 動くのは目の位置・首のわずかな傾き・髪先の遅れだけ。1 コマごとの変化は最小(目 1px)

- 手本: `pix/anims/walk.toml` と `pix/walk_gen.py`、`pix/anims/push.toml` と `pix/push_gen.py`(patches を文字の絵で描く、生成スクリプトを `pix/idle_b_gen.py` に置く、の形)。`night/common.md` の決まりに従う
- 両手を出したポーズ・チャームなし。右向き斜めの 34×96・12 色。腰・髪・ヘッドホンの形は元の絵(`pix/base.txt`)から外れない
