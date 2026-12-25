# wave — 手を振る(接頭辞 `wave`)

- 作る: `anims/wave.toml`(+ `patches/wave_*.txt`)。右手(画面の手前側の腕)を肩の高さまで上げて、手首から先を左右に振る 4 コマのループ
- 腕が上へ・右へ出るので `grow` で余白。顔は変えない(笑顔は face_smile に任せる)。体は動かさない(最大 1px)

- 手本: `pix/anims/walk.toml` と `pix/walk_gen.py`、`pix/anims/push.toml` と `pix/push_gen.py`(patches を文字の絵で描く、生成スクリプトを `pix/wave_gen.py` に置く、の形)。`night/common.md` の決まりに従う
- 両手を出したポーズ・チャームなし。右向き斜めの 34×96・12 色。腰・髪・ヘッドホンの形は元の絵(`pix/base.txt`)から外れない
