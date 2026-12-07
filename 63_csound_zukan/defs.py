# 3人の割り当て表。ここだけ書き換えれば、誰がどこを弾くかが変わる。
#
# 元の MIDI は「右手」「左手」の2本しかないので、split.py が次の3つに分ける:
#   melody  = 右手で同時に鳴る音のうち、いちばん上の音(主旋律)
#   harmony = 右手で同時に鳴る音のうち、それより下の音(ハモリ。和音のところにだけ出る)
#   left    = 左手ぜんぶ
#
# 楽器は "violin" / "trumpet" / "piano" のどれか。
# 小節番号は MIDI の頭から数えた番号(1始まり)。楽譜の繰り返し記号を展開したあとの番号なので、
# PDF の小節番号とはずれることがある。split.py を実行すると「小節 → 秒」の対応表が出る。

SECTIONS = [
    # 開始小節, melody,   harmony,   left      … 次の行の開始小節の手前まで続く
    (1,        "violin",  "trumpet", "piano"),
]

# Csound に渡すチャンネル番号(piano.csd の massign と対応させる)
CHANNEL = {"violin": 0, "trumpet": 1, "piano": 2}   # mido では 0 始まり。Csound 側では +1 して 1, 2, 3
