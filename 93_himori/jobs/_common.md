# day93 素材ジョブ 共通の決まり

人が見ていない間に、焚き火ゲーム(day93)の素材を **1 件(1 組)** 作る。このファイルのあとに `jobs/<ジョブ名>.md` を読み、その 1 件だけを作る。

## 最初に読む(この順で)
1. `70_hundred_challenge/93_himori/chars.md`(絵の共通仕様・動きの名前・モンスターの数値。**ここの名前とコマ数を守る**)
2. `70_hundred_challenge/93_himori/jobs/<ジョブ名>.md`(お題・出力先・出来上がりの基準)
3. 手本: `93_himori/design/chars/A_hero.png` `A_mage.png`(画風)、`93_himori/game/tools/gen_anim.py`(コマの作り方。`pixlib` の使い方の実例)

## 守ること
- **書いてよいのは、ジョブが指定した出力先だけ**(並列で別のジョブが動いている)。ほかのジョブ・ほかのセッションのファイルは読んでよいが書かない。`93_himori/design.md`・`93_himori/chars.md`・`93_himori/prompt.md`・`93_himori/game/lib/`・`asset1204/` 以下・日のフォルダ(`NN_*`)は**書かない**。
- 道具は `93_himori/game/tools/pixlib.py`(読むだけ。Canvas・save_png・save_sheet・save_gif・save_meta・contact_sheet・lint)。直したいときは、自分のスクリプトの中に写しを作る。自分のスクリプトは `93_himori/game/tools/gen_<ジョブ名>.py`(先頭に使い方の docstring。実行は `cd 93_himori/game/tools && uv run --no-project --with pillow --with numpy gen_<ジョブ名>.py`)。Python は必ず uv。
- 色は `93_himori/game/tools/palette_world.txt` の 32 色だけ(`.` は透明)。外から画像・音を持ち込まない。ネット検索・外部送信をしない。全部コードで作る。
- 音は `asset1204/tools/synthlib.py` と `asset1204/tools/gen_wolf_sfx.py`(声の作りの手本)を**読んで**、自分のスクリプトに写して使う。WAV は 16bit モノラル 44100Hz、最大音量 0.8(ループは 0.5)。
- git は触らない。コミットしない。
- **見て確かめる回数**: 画像を Read で見るのは 1 ジョブにつき最大 4 枚(1 枚見たら必ずそれを踏まえて直す)。寸法・色数・コマ数の検査は何回でもよい。`lint` が通ること。
- **時間**: 1 ジョブ 15 分ほどで切られる。上限に近づいたら深追いせず、今の最良の版で止める。途中で止められても、読み込めるファイル(PNG と JSON の組)を常に保つ。
- 人への確認は求めない。迷ったら自分の判断で進め、判断を報告に書く。

## 出来上がりの基準(全ジョブ共通)
- 動きは `<名前>_<動き>.png`(横一列)+ `.json`(`frame_w` `frame_h` `frames` `fps` `loop`)+ `.gif`(確認用)。静止画は `.png` だけ。キャラは `<名前>.meta.json`(chars.md の「メタ」)。
- 確認用に拡大の一覧 `93_himori/game/assets/sprites/_sheet_<ジョブ名>.png`(または音ならなし)を 1 枚作る。
- **シルエットだけで何か分かること**。暗い背景(`#161b2f`)に置いても見えること。出来が悪いものは、直せないなら消して報告に書く。
- メモ: `93_himori/game/assets/notes/<ジョブ名>.md` に、作ったものごとに 1 行(名前・大きさ・コマ数・使うときの注意)。ここだけは必ず書く。

## 最後に標準出力へ書く報告(10 行以内、日本語)
- 作ったもの(ファイル名・数・大きさ) / 検査の結果 / 決めたこと(色・形) / 自分で見て弱いと思う所(感想を隠さない)
