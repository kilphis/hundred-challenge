# icons_a — 顔アイコン(その 1)(接頭辞 `icon_`)

会話の吹き出しに使う顔アイコン(胸から上、32×32、右向き斜め、背景透明)。ゲーム中の 34×96 より顔を大きく描くので、目・髪・ヘッドホンのドットを描き直す。
`stand.png` と `base.txt`(頭まわり)を見て、髪(白と灰の影)、ヘッドホン、瞳の青(`a`)、水色のカーディガンの襟が分かる絵にする。色は palette の 12 色。

- 作る: `pix/icons/icon_neutral.txt`(基準。真顔)、`icon_smile`、`icon_surprise`、`icon_trouble`。1 文字 = 1 ドット、`.` は透明、全部 32×32 で同じ構図・同じ輪郭(表情だけ変える)
- 焼く: `cd tools/pixkit && uv run --no-project --with pillow --with numpy icon_bake.py icon_neutral icon_smile icon_surprise icon_trouble` → `pix/out/icons_sheet.png`(8 倍の一覧。見るのはこれ 1 枚)と `icons_lint.txt`
- `icon_neutral` の顔は `ref/shirayuki_cafe.png` の印象(半目のジト目・小さな真一文字の口・紺の瞳)に寄せる
- まず `icon_neutral` を作り、髪・ヘッドホン・肩の輪郭を固める。他の 3 つはそれをコピーして目・眉・口だけ変える(輪郭が動かないこと)
- 記事の決まり(輪郭は 1px の線で閉じる、影色を増やしすぎない)に沿う
