# /// script
# requires-python = ">=3.11"
# dependencies = ["lupa", "numpy"]
# ///
"""song.py の残りの行(3・4・5)を VOICEVOX に歌わせて vocal/*.wav を作る。

VOICEVOX を開いたまま(またはエンジンだけ起動して):  uv run tools/gen_lines.py [id ...]
歌わせ方(テンポ・キー・歌手・大勢のずらし)は day67 と同じ。from67/tools/gen_vocal.py の関数をそのまま使う。
1つの wav = 32拍のループ。前半16拍 = 音頭取り(この行 ×3 + Early in the morning)、後半16拍 = 大勢が応える。
"""
import sys
from pathlib import Path

import numpy as np
from lupa import LuaRuntime

DAY = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(DAY / "from67" / "tools"))
import gen_vocal as gv  # noqa: E402

OUT = DAY / "vocal"

# 節(song.py の TUNES と同じ。D ドリアンで書き、歌わせるときに day67 の transpose・octave で動かす)
CHORUS = """{
  {"A4",1},{"A4",1},{"A4",.5},{"D4",.5},{"F4",.5},{"A4",.5},
  {"G4",1},{"G4",1},{"G4",.5},{"C4",.5},{"E4",.5},{"G4",.5},
  {"A4",1},{"A4",1},{"A4",.5},{"B4",.5},{"C5",.5},{"D5",.5},
  {"C5",.5},{"A4",.5},{"G4",.5},{"E4",.5},{"D4",1},{"D4",1} }"""

# 歌詞(カタカナ読み)。書き方は from67/defs.lua の D.vocal.sets の説明と同じ(/ = 音符1つ、* = 長く歌う字)
# melody: "stomp" = 替え詞の節(音符10個)、"chorus" = Way hay の節(音符6個)
LINES = {
    "wayhay": ("chorus", "Way hay and up she rises", "ウェイ/ヘイ/エン/ダップ/シー/ライズィズ"),
    "thats": ("stomp", "That's what we do with a drunken sailor", "ザッツ/ワッ/ウィ/ドゥ/ウィ/ザ/ジュ*ラン/ケン/セイ/ラ"),
    "shave": ("stomp", "Shave his belly with a rusty razor", "シェイ/ヴィズ/ベ/リー/ウィ/ザ/ラス/ティ/レイ/ザ"),
}


def main():
    lua = LuaRuntime()
    D = lua.execute((DAY / "from67" / "defs.lua").read_text())
    gv.SR = D.sampleRate
    V = D.vocal
    D.songs.chorus = lua.eval(CHORUS)
    D.stations.chorus = D.stations.stomp  # 同じテンポ(104)
    V.octave.chorus = V.octave.stomp  # 同じ高さ

    names = list(V.candidates.values())
    ids = {s["name"]: st["id"] for s in gv.api("/singers") for st in s["styles"] if st["type"] == "frame_decode"}
    OUT.mkdir(exist_ok=True)
    rng = np.random.default_rng(69)
    want = sys.argv[1:]
    for lid, (melody, text, kana) in LINES.items():
        if want and lid not in want:
            continue
        line = kana.rstrip("/")
        print(f"{lid}  {text}")
        gv.render(D, V, ids, names, melody, "/".join([line, line, line, V.early]),
                  lambda n: OUT / f"{lid}_{n}.wav", OUT / f"{lid}_crowd.wav", rng)


if __name__ == "__main__":
    main()
