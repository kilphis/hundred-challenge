# icons_b — 顔アイコン(その 2)(接頭辞 `icon_`)

`icons_a` と同じ仕様(32×32、右向き斜め、胸から上、背景透明、palette の 12 色、`icon_bake.py` で焼く)。
`pix/icons/icon_neutral.txt` が既にあれば、それをコピーして輪郭・髪・ヘッドホンをそろえ、目・眉・口・頬だけ変える。まだ無ければ、自分で先に `icon_neutral` を描く(後から icons_a が同名を書いたら、そちらを正とする)。

- 作る: `icon_strain`(力む)、`icon_sleepy`(眠い)、`icon_shy`(照れ。頬に `6`)、`icon_sulk`(むっ)、`icon_sad`(しょんぼり)、`icon_wink`(ウインク。手前側の目を閉じる)
- 焼くのは自分のものだけ(`icon_bake.py icon_strain ...`)。`icons_sheet.png` は共有なので、自分が焼いたあとに見るなら、他のジョブの上書きで一覧が入れ替わりうることに注意
