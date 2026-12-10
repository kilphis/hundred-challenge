# 音の合成。1行ぶんの音を作り、録音機(テープ)に貯める。数値は defs.py
import wave
from functools import lru_cache
from pathlib import Path

import numpy as np

import band  # 楽団の合成(楽器・重なり方の定義は band.py の上)
from defs import BASS, KEY, SINGER, TEMPO, TUNES, VOCAL_GAIN, VOCALS, VOICES, 天気の楽器, 応えの節, 歌声の音量

RATE = 22050
HERE = Path(__file__).parent
_semi = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}
_声の順 = [SINGER] + [w for w in VOICES if w != SINGER]
_PRE = 0.04  # 行の頭の子音が拍より少し前に出ているので、その分だけ手前から切る(秒)


def hz(name):
    return 440.0 * 2 ** ((_semi[name[0]] + 12 * (int(name[1]) - 4) + KEY) / 12)


def tone(f, sec, amps):
    # 倍音を足した音(手回しオルガン風)。頭は速く立ち上がり、尻は少し減衰
    t = np.arange(round(RATE * sec)) / RATE
    w = sum(a * np.sin(2 * np.pi * f * (k + 1) * t) for k, a in enumerate(amps))
    env = np.minimum(1, t / 0.01) * np.exp(-1.5 * t) * np.minimum(1, (sec - t) / 0.03)
    return w * env


def bass_audio(kind, k, n):
    b = tone(hz(BASS[kind][k % len(BASS[kind])]), n / RATE, [1, .3])[:n]
    return 0.6 * np.pad(b, (0, n - len(b)))


def 長さ(kind, k):
    # 1行の秒数(サンプル単位で鳴らす音と一致させる)。歌声は1行4拍
    beat = 60 / TEMPO
    if kind in VOCALS:
        return round(4 * beat * RATE) / RATE
    return sum(round(RATE * d * beat) for _, d in TUNES[kind][k % len(TUNES[kind])]) / RATE


def line_audio(kind, k):
    notes = TUNES[kind][k % len(TUNES[kind])]
    beat = 60 / TEMPO
    mel = np.concatenate([tone(hz(n), d * beat, [1, .5, .3, .15]) for n, d in notes])
    return mel + bass_audio(kind, k, len(mel))


@lru_cache(maxsize=None)
def load_wav(path):
    # 44.1kHz の16bitモノラルを読み、隣り合う2つを平均して RATE(22.05kHz)に落とす
    with wave.open(path) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(np.float64) / 32768
    return (x[0::2] + x[1::2])[: len(x) // 2] / 2


def voice_audio(kind, k, who):
    # wav の (first + k) 行目を4拍ぶん切り出す。大勢なら後半16拍から
    path, first = VOCALS[kind]
    x = load_wav(str(HERE / path.format(who=who)))
    beat = 60 / TEMPO
    n = round(4 * beat * RATE)
    start = round(((16 if who == "crowd" else 0) + 4 * (first + k % 3)) * beat * RATE - _PRE * RATE)
    return np.take(x, np.arange(start, start + n), mode="wrap")  # 1行目の手前はループの末尾に回り込んでいる


def vocal_audio(kind, k, 人数=1):
    # 歌い手を人数ぶん重ねる。人が増えると少しずつ大きくなる(人数の 0.6 乗)
    who = _声の順[: max(1, min(人数, len(_声の順)))]
    voice = sum(voice_audio(kind, k, w) for w in who) / len(who) ** 0.4
    return VOCAL_GAIN * voice + bass_audio(kind, k, len(voice))


def 船員の歌(音色, tune, k, 人数):
    # 作業中の船員の声。応えの行(サビ・hub)は大勢 + 人数ぶん、呼びかけの行は音頭取り(「応え」では歌わない)
    ひとり = [w for w in _声の順 if w != "crowd"]
    if tune in 応えの節:
        who = ["crowd"] + ひとり[: 人数 - 1]
    elif 音色 == "応え":
        return 0.0
    else:
        who = ひとり[:人数]
    return 歌声の音量 * sum(voice_audio(tune, k, w) for w in who) / len(who) ** 0.4


def 一行(音色, tune, k, 場, take=0, 楽団="海"):
    # 場 = dict(声, 天気, 作業)(Machine._場)。音色: 応え / 全部 = 楽団 + 作業中の歌、歌声 = 前の形(全部 VOICEVOX)
    if 音色 == "歌声":
        人数 = 場["声"] if isinstance(場, dict) else 場
        return vocal_audio(tune, k, 人数) if tune in VOCALS else line_audio(tune, k)
    n = round(4 * 60 / TEMPO * RATE)
    x = band.render_line(tune, k, 天気の楽器[場["天気"]], TUNES, BASS, hz, TEMPO, RATE, n, take, 楽団)
    return x + 船員の歌(音色, tune, k, 場["声"]) if 場["作業"] else x


class 録音:
    # 再生 した音をテープに貯める(ノートブックは音をサーバで鳴らせないので、録って最後にまとめて渡す)
    def __init__(self, 音色="応え", 楽団="海"):
        self.音色 = 音色
        self.楽団 = 楽団
        self.テープ = []

    def 再生(self, tune, k, 歌い手=1):
        # 歌い手 = 場(Machine._場)、または (前の場, 後の場, 行の頭から何秒で変わったか)。途中で変わったら 0.25 秒で混ぜ替える
        take = len(self.テープ) % 3  # 楽団は同じ行でも3通りの揺れを順に使う(繰り返し疲れを減らす)
        if isinstance(歌い手, tuple):
            前, 後, at = 歌い手
            a, b = 一行(self.音色, tune, k, 前, take, self.楽団), 一行(self.音色, tune, k, 後, take, self.楽団)
            w = np.clip((np.arange(len(a)) / RATE - at) / 0.25, 0, 1)
            self.テープ.append(a * (1 - w) + b * w)
        else:
            self.テープ.append(一行(self.音色, tune, k, 歌い手, take, self.楽団))

    def 曲(self):
        return np.concatenate(self.テープ)
