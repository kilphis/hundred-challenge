# day55 鼻歌を曲にする

鼻歌を録音 → 音程を聞き取って音階・拍に揃える → コード・ベース・ドラムを付けて WAV と MIDI にする(Python + librosa)。

- 録音して曲に: `cd 55 && uv run hum.py rec --play`(Enter で録音を止める。初回はターミナルにマイクの許可が要る)。録音は `out/rec/日付_順番.wav`(例 `2026-12-03_2.wav`)で上書きせずに残る
- 手元の録音から: `uv run hum.py 録音.wav --play`
- オプション: `--bpm 100`(テンポ固定)、`--key Am`(調固定)、`--hum`(元の鼻歌も重ねる)、`--style dance`(曲調。`standard` / `dance` / `reggae` / `ballad`)
- 出力: `out/song.wav`(曲)、`out/song.mid`(GarageBand などで開ける)、`out/roll.png`(聞き取った音程の線と揃えた音符・コード)
- **聴き比べアプリ**: `uv run gui.py`(DearPyGui)。左右のペア A / B でそれぞれ録音を選ぶと、その録音から作った曲(`out/songs/<録音名>.wav` と `.json`・`.png`。無ければその場で作る)と並ぶ。キー 1 / 2 = A の生の声 / 曲、3 / 4 = B、Space で止める。生の声と曲は同じ時間軸(曲の頭を録音の1拍目に合わせてある)なので、再生中に 1⇄2 を押すと同じ瞬間から切り替わる。白い線のドラッグで頭出し。画面を開かずに確かめるのは `uv run gui.py --check`
- **曲調**: `styles.py` に1つずつ定義(ドラム・ベース・コードの刻みの型、音色、音量)。`STYLES` に1組コピーして書き換えると増え、聴き比べアプリの曲調の欄にも出る。書き換えたら曲は自動で作り直される(アプリは開き直す)
- 確かめ用: `uv run tools/make_test_hum.py` で30セント低く揺れるニセ鼻歌 `out/test_hum.wav` を作る

## 流れとファイル

| 段階 | 中身 | ファイル |
|---|---|---|
| 音程の線 | pYIN で f0 → MIDI 番号、全体のずれ(セント)を円平均で引く、中央値でならす | `analyze.py` |
| 音符に切る | 無声・音程の跳び・音量が落ちてからの言い直しで区切る | `analyze.py` `segment()` |
| テンポ・調 | librosa のテンポ推定、Krumhansl のプロファイルとの相関で24調から選ぶ | `analyze.py` |
| 揃える | 音階のいちばん近い音へ、16分の格子へ | `analyze.py` `quantize()` |
| コード | 小節ごとに「メロディがコードの音か」の点 + 進行のつながりで動的計画法 | `arrange.py` |
| ベース・コードの刻み・ドラム | `styles.py` の16マスの型 | `arrange.py` |
| 音 | 倍音を足し合わせる合成(numpy)、ドラムも手作り | `synth.py` |

聞き取りとコード進行の数値は `defs.py`、伴奏の型・音色・音量は `styles.py`。録音ごとの曲づくりと保存は `library.py`、聴き比べの画面は `gui.py`。
