# day69 酔いどれ水夫の状態機械(marimo)

目的: インタラクティブミュージックの**横の遷移**(どの行からどの行へ移るか)を状態遷移で表し、それを動かしながら見られる道具を作る。Drunken Sailor をゲームに組み込むとき、遷移を把握するための「道具を作るための道具」。

いまの形: 紙に書いた Node / Hub / Machine(歌の1行=1状態、Early in the morning = hub)を marimo ノートブックに打ち、状態遷移図(Mermaid)で確かめる。

- 見るだけ: `uv run marimo run song.py`(図と歩数のスライダーだけ出る)
- 書き換えながら: `uv run marimo edit song.py`(コードを直すと図と歌詞の列が描き直る)

音: 紙の `sing` の `print(self.line)` を `再生(self.tune, k)` に置き換えた。機械を最後まで回すと各状態がテープに自分の行を録り、上の再生ボタン1つで全曲(16歩・約38秒)が鳴る。節は状態ごとの `tune`(verse / chorus / hub)、旋律と速さは `TUNES` / `TEMPO` のセル。合成は numpy(手回しオルガン風、伴奏は根音だけ)。

図はコードから作る(`nodes_from` が `go` の行き先をたどる)。状態や替え詞を足せば図にも出る。

紙からの直し:
1. `Hub.__init__` に `self.switch = True`(紙は省略。無いと AttributeError、False だと最初にサビが来ない)
2. `next(self.verses)` → `iter(verses)` を通す(リストに next は使えない)
3. `sing` は print の代わりに歌った行を返す(図の横に並べるため)。`Machine.log` と `name` は紙に無い

元の紙: `IMG_0570.JPG`

marimo の解説: `marimo_explainer.html`(セルの依存図・決まり・コマンド)

day67 から写した素材: `from67/`(day67 と同じ並び。歌声は状態 1 = `vocal/en/*_stomp.wav`、状態 6 = `vocal/en/verses/longboat_*.wav`、各4人+大勢。`tools/gen_vocal.py` は `from67/defs.lua` を読んで `from67/vocal/` に書く)。song.py からはまだ使っていない。
