# /// script
# requires-python = ">=3.11"
# dependencies = ["lupa", "numpy"]
# ///
"""歌声の辛さを減らす案を、同じ区間(綱を引く: 替え詞×3+hub、サビ×3+hub)で聞き比べる音を作る。

VOICEVOX のエンジンを起動したまま:  uv run tools/voice_compare.py
出力: shots/声の比べ/{A..E}.wav と 声の比べ.html(聞き比べのページ)
A いまのまま / B 遠くの甲板(同じ声を遠く・厚く) / C 日本語の替え歌 / D 掛け声だけ(歌は楽団、引く拍で掛け声) / E C を遠くの甲板で
"""
import json
import sys
import urllib.parse
import urllib.request
import wave
from pathlib import Path

import numpy as np
from lupa import LuaRuntime

DAY = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(DAY))
sys.path.insert(0, str(DAY / "from67" / "tools"))
import band  # noqa: E402
import gen_vocal as gv  # noqa: E402
import sound  # noqa: E402
from defs import BASS, TEMPO, TUNES, 天気の楽器, 歌声の音量  # noqa: E402

OUT = DAY / "shots" / "声の比べ"
JA = DAY / "vocal_ja"
R = sound.RATE
BEAT = 60 / TEMPO
N = round(4 * BEAT * R)
天気, 声 = 2, 3  # 時化(楽器3段)、声3つ
ひとり = ["青山龍星", "玄野武宏", "麒ヶ島宗麟"]
道 = [("sailor", k) for k in range(3)] + [("hub", 0)] + [("chorus", k) for k in range(3)] + [("hub", 0)]

# 日本語の替え歌(仮の詞。音符の数に合わせる / = 音符1つ)。書き換えて試してよい
JA_LINES = {
    "verse": "ノ/ン/ダ/ク/レ/ノ/スイ/フ/ドウ/スル",  # のんだくれの すいふ どうする
    "chorus": "ヨー/ソー/レ/ヒ/ケ/ヨ",  # よーそーれ ひけよ
}
JA_EARLY = "ア/サ/ハ/ヤ/ク/ニ"  # あさはやくに(Early in the morning)
CHORUS = """{
  {"A4",1},{"A4",1},{"A4",.5},{"D4",.5},{"F4",.5},{"A4",.5},
  {"G4",1},{"G4",1},{"G4",.5},{"C4",.5},{"E4",.5},{"G4",.5},
  {"A4",1},{"A4",1},{"A4",.5},{"B4",.5},{"C5",.5},{"D5",.5},
  {"C5",.5},{"A4",.5},{"G4",.5},{"E4",.5},{"D4",1},{"D4",1} }"""
# 掛け声(話し声で作る。熱血・ノーマルを重ねて大勢に)
SHOUTS = {"chorus": "ヨイサ", "hub": "ヘイ"}
SHOUT_VOICES = [81, 11, 21, 53, 40]


def make_ja():
    lua = LuaRuntime()
    D = lua.execute((DAY / "from67" / "defs.lua").read_text())
    gv.SR = D.sampleRate
    V = D.vocal
    D.songs.chorus = lua.eval(CHORUS)
    D.stations.chorus = D.stations.stomp
    V.octave.chorus = V.octave.stomp
    ids = {s["name"]: st["id"] for s in gv.api("/singers") for st in s["styles"] if st["type"] == "frame_decode"}
    JA.mkdir(exist_ok=True)
    rng = np.random.default_rng(69)
    for lid, sid in (("verse", "stomp"), ("chorus", "chorus")):
        line = JA_LINES[lid]
        print("日本語", lid)
        gv.render(D, V, ids, ひとり, sid, "/".join([line, line, line, JA_EARLY]),
                  lambda n, lid=lid: JA / f"{lid}_{n}.wav", JA / f"{lid}_crowd.wav", rng)


def ja_slice(tune, k, who):
    lid, first = {"sailor": ("verse", 0), "chorus": ("chorus", 0), "hub": ("verse", 3)}[tune]
    x = sound.load_wav(str(JA / f"{lid}_{who}.wav"))
    start = round(((16 if who == "crowd" else 0) + 4 * (first + k % 3)) * BEAT * R - 0.04 * R)
    return np.take(x, np.arange(start, start + N), mode="wrap")


def ja_sing(tune, k):
    who = (["crowd"] + ひとり[: 声 - 1]) if tune in ("chorus", "hub") else ひとり[:声]
    return 歌声の音量 * sum(ja_slice(tune, k, w) for w in who) / len(who) ** 0.4


def talk(text, sid):
    q = json.loads(urllib.request.urlopen(urllib.request.Request(
        gv.HOST + "/audio_query?" + urllib.parse.urlencode(dict(text=text, speaker=sid)), b"", {}), timeout=60).read())
    q.update(outputSamplingRate=R, outputStereo=False, speedScale=1.15, volumeScale=1.4, prePhonemeLength=0.0, postPhonemeLength=0.05)
    raw = gv.api("/synthesis", q, speaker=sid)
    with wave.open(__import__("io").BytesIO(raw)) as w:
        return np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(np.float64) / 32768


def shout(text, rng):
    xs = []
    for sid in SHOUT_VOICES:
        x = talk(text, sid)
        lag = int(rng.uniform(0, 0.03) * R)
        xs.append(np.pad(x, (lag, 0)))
    n = max(len(x) for x in xs)
    return sum(np.pad(x, (0, n - len(x))) for x in xs) / len(xs) ** 0.5


def far(x, rng):
    # 遠くの甲板: ずらした写しで厚くし、高い方を丸め、残響を足し、少し引っ込める
    y = x.copy()
    for ms in (19, 31, 47):
        d = int(ms / 1000 * R)
        y[d:] += 0.6 * x[:-d]
    a = 0.35  # 1次の低域通過
    for i in range(1, len(y)):
        y[i] = y[i - 1] + a * (y[i] - y[i - 1])
    t = np.arange(int(1.4 * R)) / R
    ir = rng.standard_normal(len(t)) * np.exp(-t / 0.35) * 0.04
    ir[0] = 1.0
    wet = np.fft.irfft(np.fft.rfft(y, len(y) + len(ir)) * np.fft.rfft(ir, len(y) + len(ir)))[: len(y)]
    return 0.45 * wet


def save(path, x):
    x = x / np.abs(x).max() * 0.9
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(R)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(f"  {path.relative_to(DAY)}  {len(x) / R:.1f}s")


def main():
    if "--skip-ja" not in sys.argv:
        make_ja()
    OUT.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(1)
    楽団 = np.concatenate([band.render_line(t, k, 天気の楽器[天気], TUNES, BASS, sound.hz, TEMPO, R, N, i % 3)
                         for i, (t, k) in enumerate(道)])
    英 = np.concatenate([sound.船員の歌("全部", t, k, 声) for t, k in 道])
    日 = np.concatenate([ja_sing(t, k) for t, k in 道])
    掛け = np.zeros(len(楽団) + R)
    cache = {}
    for i, (t, k) in enumerate(道):
        if t in SHOUTS:
            s = cache.setdefault(t, shout(SHOUTS[t], rng))
            at = i * N - int(0.05 * R)  # 母音を拍に乗せるため少し手前から
            掛け[at: at + len(s)] += 2.2 * s[: len(掛け) - at]
    掛け = 掛け[: len(楽団)]
    save(OUT / "A_いまのまま.wav", 楽団 + 英)
    save(OUT / "B_遠くの甲板.wav", 楽団 + far(英, rng))
    save(OUT / "C_日本語の替え歌.wav", 楽団 + 日)
    save(OUT / "D_掛け声だけ.wav", 楽団 + 掛け)
    save(OUT / "E_日本語を遠くの甲板で.wav", 楽団 + far(日, rng))


if __name__ == "__main__":
    main()
