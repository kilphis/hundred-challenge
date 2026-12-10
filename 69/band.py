"""楽団: 歌声の代わりに楽器で1行を鳴らす(numpy だけの合成)。

歌詞の代わりに「どの楽器が旋律を弾くか」で状態を聞き分ける。
乗客(人数)は「歌い手が増える」ではなく「楽器が1つずつ加わる」(縦の遷移)。
調整は上の定義(LEADS・CELTIC_LEADS・BANDS・LAYERS・GAIN)だけを触れば済む。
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
# ケルトの楽団。ティンホイッスル・フィドル・ユーリアンパイプス・ハープ・ブズーキ・ボーラン(枠太鼓)。
# 手風琴の代わりに、笛と弓と袋笛が旋律を持ち回る。1節の中で楽器が入れ替わるので、状態が耳で分かれる
CELTIC_LEADS = {
    "sailor": ["whistle"],  # 1 What shall we do … = ティンホイッスル
    "hub": ["fiddle"],  # 2 Early in the morning = フィドル(hub は弓で受ける)
    "chorus": ["fiddle", "pipes"],  # 3 Way hay = フィドル+ユーリアンパイプス
    "thats": ["flute"],  # 4 That's what we do = 木の笛
    "shave": ["pipes"],  # 5 Shave his belly = ユーリアンパイプス
    "longboat": ["harp"],  # 6 Put him in a long boat = ハープ
}
# 楽団の種類。leads = 旋律の楽器、perc = 足踏み/ボーラン、chord = 和音(はじく/分散)、
# drone = 低く伸ばす持続音、partner = 人数4で旋律を1オクターブ下から重ねる楽器、harmony = 人数5の3度上
BANDS = {
    "海": dict(leads=LEADS, perc="stomp", chord="pluck", drone=False, partner=None, harmony="fiddle"),
    "ケルト": dict(leads=CELTIC_LEADS, perc="bodhran", chord="bouzouki", drone=True, partner="harp", harmony="flute"),
}
TUNE_OF = {"sailor": "verse", "thats": "verse", "shave": "verse", "longboat": "verse"}  # 節は替え詞で同じ
# 人数で足されるもの(縦の遷移)。1人目 = 旋律+低音、そこから順に加わる
LAYERS = ["旋律+低音", "足踏み+手拍子", "裏拍の和音", "旋律を1オクターブ下で重ねる", "3度上の合いの手"]
GAIN = dict(lead=0.55, bass=0.5, stomp=0.6, clap=0.18, strum=0.16, double=0.3, harmony=0.22,
            bodhran=0.5, rim=0.15, pick=0.2, drone=0.1)
SWING = 0.008  # 音の出だしを毎回少し揺らす幅(秒)。同じ行を何度聞いても機械的に揃わない
OCTAVE = {"whistle": 12, "pluck": 0, "reed": 0, "fiddle": 0, "harp": 0, "pipes": 0, "flute": 0, "bouzouki": 0}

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
    if kind == "harp":  # ハープ: 柔らかい出だし、倍音は低い方だけ、長めに響く
        w = sum(np.sin(2 * np.pi * f * h * t) / h ** 1.5 * np.exp(-t * (1.0 + 1.1 * h)) for h in range(1, 7))
        return w * _env(t, sec + 0.3, 0.004, release=0.15) * 0.9
    if kind == "pipes":  # ユーリアンパイプス: 鼻にかかった二枚リード。全倍音が出て、息が切れずに伸びる
        w = sum(np.sin(2 * np.pi * f * h * t) / h ** 0.7 * (1.6 if h in (3, 4, 5) else 1) for h in range(1, 14))
        w += 0.5 * sum(np.sin(2 * np.pi * f * 1.003 * h * t) / h for h in range(1, 6))
        return w * _env(t, sec, 0.02, release=0.03) * 0.16
    if kind == "flute":  # 木の笛: 笛より丸く、息が多め。ゆっくり立ち上がり、遅れてビブラート
        vib = 0.003 * np.minimum(1, t / 0.3) * np.sin(2 * np.pi * 5 * t)
        ph = 2 * np.pi * f * np.cumsum(1 + vib) / rate
        w = np.sin(ph) + .25 * np.sin(2 * ph) + .08 * np.sin(3 * ph) + .06 * rng.standard_normal(len(t))
        return w * _env(t, sec, 0.06, release=0.06) * 0.7
    if kind == "bouzouki":  # ブズーキ: 複弦(わずかにずれた2本)で、はじく強さが強く金属的
        w = 0
        for det in (1.0, 1.004):
            w = w + sum(np.sin(2 * np.pi * f * det * h * t) / h ** 0.8 * np.exp(-t * (3.5 + 1.4 * h)) for h in range(1, 11))
        return w * _env(t, sec, 0.002, release=0.03) * 0.6
    if kind == "drone":  # パイプスのドローン: 低い根音を伸ばし続ける
        w = sum(np.sin(2 * np.pi * f * h * t) / h ** 1.3 for h in range(1, 9))
        return w * _env(t, sec, 0.15, release=0.2) * 0.5
    raise ValueError(kind)


def stomp(rate):
    t = np.arange(round(rate * 0.18)) / rate
    f = 45 + 70 * np.exp(-t * 30)  # 踏み板: 下がっていく低い音
    return np.sin(2 * np.pi * np.cumsum(f) / rate) * np.exp(-t * 22)


def bodhran(rate, rng, strength=1.0):
    # ボーラン(枠太鼓): 皮の低い胴鳴り(ピッチが落ちる)と、先にくる打ち棒の擦れ
    t = np.arange(round(rate * 0.22)) / rate
    f = 70 + 55 * np.exp(-t * 28)
    body = np.sin(2 * np.pi * np.cumsum(f) / rate) * np.exp(-t * 16)
    skin = np.diff(rng.standard_normal(len(t) + 1)) * np.exp(-t * 90) * 0.25
    return (body + skin) * strength


def rim(rate, rng):
    # 棒の先で枠をこつんと叩く軽い音(裏拍・弱拍)
    t = np.arange(round(rate * 0.06)) / rate
    return (np.sin(2 * np.pi * 900 * t) * .5 + np.diff(rng.standard_normal(len(t) + 1)) * .3) * np.exp(-t * 80)


def clap(rate, rng):
    t = np.arange(round(rate * 0.12)) / rate
    n = np.diff(rng.standard_normal(len(t) + 1))  # 差分で低い方を削る
    return n * np.exp(-t * 35)


def render_line(kind, k, 人数, tunes, bass_roots, hz, tempo, rate, length, take=0, 楽団="海"):
    """1行(4拍)を楽団で鳴らす。length サンプルちょうどで返す(歌声と同じ長さ)。楽団 = BANDS のキー"""
    B = BANDS[楽団]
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

    leads = B["leads"][kind]
    for inst in leads:
        melody(inst, 0, 0, GAIN["lead"] / len(leads) ** 0.5)
    for b in (0, 2):  # 低音: 1拍目と3拍目に根音、3拍目は5度上
        put(voice("bass", hz(shift(root, 4 if b else 0)) / 2, 1.8 * beat, rate, rng), b * beat, GAIN["bass"])
    if B["drone"]:  # 袋笛のドローン: 根音を1行ずっと低く伸ばす(1人目から)
        put(voice("drone", hz(shift(root, 0)) / 2, 4 * beat, rate, rng), 0, GAIN["drone"])
    if 人数 >= 2:
        for b in range(4):
            if B["perc"] == "bodhran":  # 強拍に胴鳴り、裏拍に軽い打ち、弱拍に枠のこつん
                put(bodhran(rate, rng, 1.0 if b % 2 == 0 else 0.7), b * beat, GAIN["bodhran"])
                put(bodhran(rate, rng, 0.35), (b + 0.5) * beat, GAIN["bodhran"])
                if b % 2:
                    put(rim(rate, rng), b * beat, GAIN["rim"])
            else:
                put(stomp(rate), b * beat, GAIN["stomp"])
                if b % 2:
                    put(clap(rate, rng), b * beat, GAIN["clap"])
    if 人数 >= 3:
        chord = [shift(root[0] + "4", s) for s in (0, 2, 4)]
        if B["chord"] == "bouzouki":  # 8分音符の分散和音(根音・5度・3度・5度)
            for i, c in enumerate([chord[0], chord[2], chord[1], chord[2]] * 2):
                put(voice("bouzouki", hz(c) / 2, 0.45 * beat, rate, rng), i * 0.5 * beat, GAIN["pick"])
        else:  # 裏拍に3和音(根音・3度・5度)をはじく
            for b in range(4):
                for j, c in enumerate(chord):
                    put(voice("pluck", hz(c), 0.4 * beat, rate, rng), (b + 0.5) * beat + 0.006 * j, GAIN["strum"])
    if 人数 >= 4:
        partner = B["partner"] or ("fiddle" if "reed" in leads or "whistle" in leads else "reed")
        melody(partner, -12 - OCTAVE[partner], 0, GAIN["double"])
    if 人数 >= 5:
        melody(B["harmony"], 0, 2, GAIN["harmony"])
    return out[:length]
