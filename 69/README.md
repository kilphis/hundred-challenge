# day69 酔いどれ水夫の状態機械(marimo)

目的: インタラクティブミュージックの**横の遷移**(どの行からどの行へ移るか)を状態遷移で表し、それを動かしながら見られる道具を作る。Drunken Sailor をゲームに組み込むとき、遷移を把握するための「道具を作るための道具」。

いまの形: 紙に書いた Node / Hub / Machine(歌の1行=1状態、Early in the morning = hub)を marimo ノートブックに打ち、状態遷移図(Mermaid)で確かめる。

- 見るだけ: `uv run marimo run song.py`(図と歩数のスライダーだけ出る)
- 書き換えながら: `uv run marimo edit song.py`(コードを直すと図と歌詞の列が描き直る)

音: 紙の `sing` の `print(self.line)` を `再生(self.tune, k)` に置き換えた。機械を最後まで回すと各状態がテープに自分の行を録り、上の再生ボタン1つで全曲が鳴る(サイコロしだいで長さが変わる。例: 34歩・約157秒)。節は状態ごとの `tune`(sailor / hub / chorus / thats / shave / longboat)、旋律と速さは `TUNES` / `TEMPO` のセル。

- 全部の状態を歌声で鳴らす。wav から行ごとに4拍ずつ切り出す(`VOCALS`・`SINGER`。既定は音頭取り 青山龍星、`"crowd"` で大勢)。下に合成の根音を敷く
- 1・6・2(hub)は day67 の録音(`from67/vocal/`)、3・4・5 は `uv run tools/gen_lines.py` で作った `vocal/`(day67 の `gen_vocal.py` の関数を借りる。歌詞はカタカナ読みの英語で `LINES`、VOICEVOX を起動しておく)
- 合成の旋律(`TUNES`・手回しオルガン風)は、`VOCALS` に無い tune のときだけ使う
- テンポとキーは歌声に合わせた: `TEMPO = 104`(day67 の踏み鳴らしの bpm)、`KEY = -5`(D ドリアン → A ドリアン)
- 歌声の音量は `VOCAL_GAIN`

図はコードから作る(`nodes_from` が `go` の行き先をたどる)。状態や替え詞を足せば図にも出る。

紙からの直し:
1. `Hub.__init__` に `self.switch = True`(紙は省略。無いと AttributeError、False だと最初にサビが来ない)
2. `next(self.verses)` → `iter(verses)` を通す(リストに next は使えない)
3. `sing` は print の代わりに歌った行を返す(図の横に並べるため)。`Machine.log` と `name` は紙に無い

元の紙: `IMG_0570.JPG`

marimo の解説: `marimo_explainer.html`(セルの依存図・決まり・コマンド)

day67 から写した素材: `from67/`(day67 と同じ並び。歌声は状態 1 = `vocal/en/*_stomp.wav`、状態 6 = `vocal/en/verses/longboat_*.wav`、各4人+大勢。`tools/gen_vocal.py` は `from67/defs.lua` を読んで `from67/vocal/` に書く)。song.py の状態 1・6 で使っている。

 出来事ボタンで予約→実行
     song.py に「嵐・到着・乗客が増える」のボタンを足します。押すと遷移が予約され、図の矢印が点滅して、行の終わりで実行されます。命令した時刻と実行された時刻のずれも出します。CLAUDE.md の「見たい流れ」にいちばん近い案です
  2. 矢印に重み＋サイコロ
     hub からの分かれ道を確率で選びます。出来事は行き先を命令せず、重みを傾けるだけです。矢印の太さと数字で重みを見せます（マルコフ連鎖の参考図の考え方）
  3. day67 の歌声を混ぜる
     状態 1・6 は day67 の歌声の wav から行ごとに切り出して鳴らし、残りは合成で鳴らします。テンポとキーは歌声に合わせます
❯ 4. 再生に合わせて図が光る
     いまはスライダーを手で動かしています。これを、音の再生位置に合わせて図の光が自動で進む形にします（anywidget を使います）
