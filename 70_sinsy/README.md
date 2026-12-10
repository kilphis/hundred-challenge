# sinsy/

Sinsy(名工大の歌声合成。Web サービス)で、英語の男声低音を歌わせる。画面のつまみを動かしながら聴き比べられる。

## 使い方
```
uv run serve.py          # ブラウザが開く(http://127.0.0.1:8765/)。止めるのは Ctrl+C
```
画面で楽譜(1行1音)を書き、声・音程・alpha・ビブラート・テンポを動かして「歌う」。
「音程で聴き比べ」「alpha で聴き比べ」は、値を変えた版をまとめて作って並べる。各カードで再生・wav 保存・設定の呼び戻しができる。

楽譜の書き方(`songs/twinkle.txt` が手本。詳しくは `score.py` の先頭):
```
C3 1 Twin-     # 音名 長さ 歌詞。長さは四分音符=1。歌詞末尾の - は「次の音に同じ単語が続く」
C3 1 kle
R  1           # 休符
```

CLI で使うとき:
```
uv run make_score.py songs/twinkle.txt out/x.musicxml --bpm 90
uv run sing.py out/x.musicxml -o out/x.wav --voice m00003e_beta --alpha 0.6 --pitch -5
afplay out/x.wav
```

## 構成
| ファイル | 役割 |
|---|---|
| `serve.py` | 画面を出し、楽譜と値を Sinsy に取り次いで wav を返すローカルサーバー(127.0.0.1 のみ) |
| `index.html` | 画面(自己完結。`serve.py` が配る) |
| `score.py` | テキスト楽譜 → MusicXML(音名・半音・付点・休符・歌詞の単語つなぎ) |
| `songs/` | テキスト楽譜(`twinkle.txt` = きらきら星) |
| `make_score.py` / `sing.py` | 画面を使わない CLI |
| `out/` | 試作の wav(git 管理外) |

## わかったこと(2026-12-10)
- 古い `sinsy-cli`(PyPI 2016)は旧画面用でいまのサイトには合わない。新サイトの画面が呼ぶ `POST https://sinsy.sp.nitech.ac.jp/api/synthesize`(multipart の `score` + クエリ `voice_name` `alpha` `vibpow` `f0shift`)を直接叩く。
- ブラウザから直接 Sinsy を呼ぶと CORS で弾かれるはずなので、`serve.py` が取り次ぐ(CORS 自体は確かめていない。取り次ぎで動くのでそのままにした)。
- 英語の声は3つだけ: `m00003e_beta`(男声・HMM)、`f00002e`(女声・HMM)、`f00002e_dnn_beta5`(女声・DNN)。**英語の男声は1つだけ**。
- 測定(基本周波数、楽譜は C3〜A3 = 131〜220Hz): `alpha` 0.55 で中央値 166Hz、`pitch -5` で 124Hz(半音単位で下がる)。画面経由でも同じ値になった。
- `alpha` は上げるほど声がこもる。0.6 が無難、0.65 はかなりこもる、**0.7 以上は崩れる**(高域ノイズ)ので画面の上限は 0.68。0.45 未満は変化しなかった。
- 歌詞の聞き取りやすさ・低音らしさは耳で確かめていない(Claude は音を聴けない)。

## 前提と限界
- 外部サービス(名工大)に楽譜を送る。個人的な歌詞・曲は送らないこと。
- 1回の合成は5分まで(旧サービスの制限。新サイトでは未確認)。
- Sinsy は1音1音節。歌詞の数 = 音符の数。拍子は 4/4 固定、4拍ごとに区切れるよう長さを選ぶ。
- サイトの API は予告なく変わりうる。
