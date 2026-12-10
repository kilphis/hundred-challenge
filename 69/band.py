"""楽団: 歌声の代わりに楽器で1行を鳴らす(numpy だけの合成)。

歌詞の代わりに「どの楽器が旋律を弾くか」で状態を聞き分ける。
乗客(人数)は「歌い手が増える」ではなく「楽器が1つずつ加わる」(縦の遷移)。
調整は上の定義(LEADS・LAYERS・GAIN)だけを触れば済む。
"""

import zlib

import numpy as np

# 状態ごとに旋律を弾く楽器(歌詞の代わりの目印)。どれも TUNES の節で弾く
LEADS = {
    "sailor": ["reed"],  # 1 What shall we do … = 手風琴(リード)
    "hub": ["reed"],  # 2 Early in the morning
    "chorus": ["reed", "fiddle"],  # 3 Way hay = 全員(リード+弓)
    "thats": ["whistle"],  # 4 That's what we do = 笛(1オクターブ上)
    "shave": ["fiddle"],  # 5 Shave his belly = 弓
    "longboat": ["pluck"],  # 6 Put him in a long boat = はじく弦
}
TUNE_OF = {"sailor": "verse", "thats": "verse", "shave": "verse", "longboat": "verse"}  # 節は替え詞で同じ
# 人数で足されるもの(縦の遷移)。1人目 = 旋律+低音、そこから順に加わる
LAYERS = ["旋律+低音", "足踏み+手拍子", "裏拍の和音", "旋律を1オクターブ下で重ねる", "3度上の合いの手"]
GAIN = dict(lead=0.55, bass=0.5, stomp=0.6, clap=0.18, strum=0.16, double=0.3, harmony=0.22)
SWING = 0.008  # 音の出だしを毎回少し揺らす幅(秒)。同じ行を何度聞いても機械的に揃わない
OCTAVE = {"whistle": 12, "pluck": 0, "reed": 0, "fiddle": 0}

_LETTERS = "CDEFGAB"  # D ドリアンは臨時記号なし → 3度は音名を2つずらすだけで調に合う


def shift(name, steps):
    # 音名を調の中で steps 段ずらす("A4", 2) → "C5"
    i = _LETTERS.index(name[0]) + steps
    return _LETTERS[i % 7] + str(int(name[1]) + i // 7)


def _env(t, sec, attack, release=0.04, decay=0.0):
    return np.minimum(1, t / attack) * np.exp(-decay * t) * np.clip((sec - t) / release, 0, 1)


def voice(kind, f, sec, rate, rng):
    t = np.arange(max(1, round(rate * sec))) / rate
    if kind == "reed":  # 手風琴: 少しずらした2枚のリード(うなり)。奇数倍音が強い
        hs = [1, .55, .5, .3, .25, .15, .1]
        w = sum(a * (np.sin(2 * np.pi * f * (k + 1) * t) + np.sin(2 * np.pi * f * 1.004 * (k + 1) * t))
                for k, a in enumerate(hs)) / 2
        return w * _env(t, sec, 0.025, decay=0.4) * 0.5
    if kind == "fiddle":  # 弓: のこぎり波を高い方で落とし、遅れてかかるビブラート
        vib = 0.004 * np.minimum(1, t / 0.25) * np.sin(2 * np.pi * 5.5 * t)
        ph = 2 * np.pi * f * np.cumsum(1 + vib) / rate
        w = sum(np.sin(k * ph) / k * np.exp(-k / 7) for k in range(1, 13))
        return w * _env(t, sec, 0.05, release=0.06) * 0.8
    if kind == "whistle":  # 笛: ほぼ正弦波に息の雑音を少し
        w = np.sin(2 * np.pi * f * t) + .08 * np.sin(4 * np.pi * f * t) + .04 * rng.standard_normal(len(t))
        return w * _env(t, sec, 0.03, release=0.05) * 0.7
    if kind in ("pluck", "bass"):  # はじく弦: 高い倍音ほど早く消える
        d0, d1 = (2.0, 1.2) if kind == "pluck" else (3.0, 1.8)
        w = sum(np.sin(2 * np.pi * f * h * t) / h * np.exp(-t * (d0 + d1 * h)) for h in range(1, 9))
        return w * _env(t, sec, 0.003, release=0.02)
    raise ValueError(kind)


def stomp(rate):
    t = np.arange(round(rate * 0.18)) / rate
    f = 45 + 70 * np.exp(-t * 30)  # 踏み板: 下がっていく低い音
    return np.sin(2 * np.pi * np.cumsum(f) / rate) * np.exp(-t * 22)


def clap(rate, rng):
    t = np.arange(round(rate * 0.12)) / rate
    n = np.diff(rng.standard_normal(len(t) + 1))  # 差分で低い方を削る
    return n * np.exp(-t * 35)


def render_line(kind, k, 人数, tunes, bass_roots, hz, tempo, rate, length, take=0):
    """1行(4拍)を楽団で鳴らす。length サンプルちょうどで返す(歌声と同じ長さ)"""
    rng = np.random.default_rng(zlib.crc32(repr((kind, k, 人数, take)).encode()))  # 毎回同じ揺れ(再現できる)
    beat = 60 / tempo
    tune = TUNE_OF.get(kind, kind)
    notes = tunes[tune][k % len(tunes[tune])]
    root = bass_roots[kind][k % len(bass_roots[kind])]
    out = np.zeros(length + rate)  # 余韻のはみ出しぶん長めに作って最後に切る

    def put(x, at, gain):
        i = max(0, round((at + rng.uniform(-SWING, SWING)) * rate))
        x = x[: len(out) - i]
        out[i: i + len(x)] += gain * rng.uniform(0.9, 1.05) * x

    def melody(inst, semis, step, gain):
        at = 0.0
        for name, d in notes:
            n = shift(name, step)
            put(voice(inst, hz(n) * 2 ** ((semis + OCTAVE[inst]) / 12), d * beat * 0.95, rate, rng), at, gain)
            at += d * beat

    leads = LEADS[kind]
    for inst in leads:
        melody(inst, 0, 0, GAIN["lead"] / len(leads) ** 0.5)
    for b in (0, 2):  # 低音: 1拍目と3拍目に根音、3拍目は5度上
        put(voice("bass", hz(shift(root, 4 if b else 0)) / 2, 1.8 * beat, rate, rng), b * beat, GAIN["bass"])
    if 人数 >= 2:
        for b in range(4):
            put(stomp(rate), b * beat, GAIN["stomp"])
            if b % 2:
                put(clap(rate, rng), b * beat, GAIN["clap"])
    if 人数 >= 3:  # 裏拍に3和音(根音・3度・5度)をはじく
        chord = [shift(root[0] + "4", s) for s in (0, 2, 4)]
        for b in range(4):
            for j, c in enumerate(chord):
                put(voice("pluck", hz(c), 0.4 * beat, rate, rng), (b + 0.5) * beat + 0.006 * j, GAIN["strum"])
    if 人数 >= 4:
        partner = "fiddle" if "reed" in leads or "whistle" in leads else "reed"
        melody(partner, -12 - OCTAVE[partner], 0, GAIN["double"])
    if 人数 >= 5:
        melody("fiddle", 0, 2, GAIN["harmony"])
    return out[:length]
