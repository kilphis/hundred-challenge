# resume 2026-12-09 状況で変わる歌(アダプティブミュージック)

手順の元: スキル `adaptive-music`(`~/.claude/skills/adaptive-music/SKILL.md`)。提案は proposals.md の「P12 天気と到着で歌を展開させる」(決定: b + 替え詞)。

## やったこと

- 替え詞を毎周ランダムに(ユーザー案): `defs.lua` の `D.vocal.verses`(19行、最初の1周は sailor)、`D.vocal.early`
- `tools/gen_vocal.py` に `verses [id ...]` モード(本体は `render()` に切り出し。既存の生成結果は変わらない)。歌声は `vocal/en/verses/<id>_<歌手>.wav` と `<id>_crowd.wav`
- `music.lua`: `verseFile` `vocalFiles` `swap` `crossed` `stepVerse` `M.verseLabel` `M.seekBeat`。音頭取りは拍 20(後半の1/4)、大勢は拍 4 で替える
- 左下に今の替え詞(`draw_ui.lua` の `U.verseTag`、`main.lua` の draw)
- `--check` に替え詞の歌声の有無、`--audiotest`(窓なし・音量0で鳴らし、拍を飛ばして切り替えを確かめる。`conf.lua` `main.lua` `tools.lua`)
- README に「替え詞(毎周ランダム)」の節
- 歌声は19行ぶん生成済み(155MB、git 外)。試聴 `vocal/en/verses/_試聴_青山龍星.wav`(各行の音頭取りの部分を順に、2.9分)。`--audiotest` OK

## 残り: b 着港に合わせて歌を締める

設計(スキルの手順4):
1. 着く時刻の見積もり: 残り距離 ÷ いまの速さ(`ship.lua` の距離・speed、`D.stages` の len の合計)。到着の処理は `voyage.lua` の `V.update` / `V.land`、歓声は `shout.lua` の `H.arrive`(duck で歌を下げている)
2. 見積もりが1ループ(約18.5秒)を切ったら Pre-end: 踏み鳴らしの声を「Early in the morning」(1行=4拍)の繰り返しに替える。替え詞の差し替え(`stepVerse`)はそこで止める
   - 部品が要る: 4拍ぶんの音頭+応えのループ。いちばん軽いのは、既存の stomp の声の拍 12〜16(音頭)と 28〜32(応え)を4拍ごとに `seek` で戻して繰り返すやり方(新しい WAV 不要)
3. 着いたら次の小節頭(4拍格子)で End: 最後の「D4・D4」を全員で歌い切る → そのあと歓声。duck は End のあとに回す
4. 遷移ログ「命令 t=… → 実行 t=…(待ち …秒)」を出す。`--audiotest` に Pre-end と End の確かめを足す

## 注意

- 文脈を節約するため、`./outline.sh 67` → `grep -n` → `sed -n` で読む
- 今日(12-09)中に終える。明日の朝に `67_<名前>/` へ改名され、編集できなくなる
