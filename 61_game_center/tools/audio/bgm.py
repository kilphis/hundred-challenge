"""BGM day.wav: 112 BPM、A 8小節 + B 8小節 を 2周(32小節 = 68.6秒)。

継ぎ目なしループの作り方: 曲の長さ L のうしろに尾(リリース・ディレイ)用の余白を取って
全部を一直線に描き、余白に残った音を頭に足し戻す(フィルタもディレイも線形なので、
足し戻した結果は「前の周の続き」と同じになる)。
"""
import numpy as np

from .synth import (SR, adsr, bandpass, decay, delay, highpass, lowpass, midi,
                    noise, ns, place, pulse, sweep, triangle, vibrato)

BPM = 112
BEAT = 60 / BPM            # 23625 サンプルちょうど
BAR = 4 * BEAT
SWING = 0.56               # 16分の裏を少し遅らせて跳ねさせる
TAIL = 4.0                 # 尾の余白(秒)

# コード(小節ごと。2つあるものは 2拍ずつ)。音はルートからの半音
Q = {"maj7": [0, 4, 7, 11], "m7": [0, 3, 7, 10], "7": [0, 4, 7, 10],
     "m9": [0, 3, 7, 10, 14], "9": [0, 4, 7, 10, 14], "6": [0, 4, 7, 9]}
A_CH = [[("C", "maj7")], [("A", "m7")], [("D", "m7")], [("G", "7")],
        [("C", "maj7")], [("A", "7")], [("D", "m9")], [("G", "9")]]
B_CH = [[("F", "maj7")], [("E", "m7")], [("D", "m7")], [("C", "maj7")],
        [("F", "maj7")], [("E", "7")], [("A", "m9")], [("D", "9"), ("G", "7")]]
ROOT = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}

# メロディ (小節内の拍, 長さ拍, MIDI)。C5 = 72
A_MEL = [
    [(0, 1.5, 76), (1.5, 0.5, 79), (2, 1, 83), (3, 1, 81)],
    [(0, 1.5, 79), (1.5, 0.5, 76), (2, 1.5, 72)],
    [(0, 0.5, 74), (0.5, 0.5, 77), (1, 1, 81), (2, 1, 84), (3, 0.5, 83), (3.5, 0.5, 81)],
    [(0, 2, 79), (2, 0.5, 77), (2.5, 0.5, 74), (3, 1, 71)],
    [(0, 0.5, 72), (0.5, 0.5, 76), (1, 0.5, 79), (1.5, 1.5, 83), (3, 0.5, 81), (3.5, 0.5, 79)],
    [(0, 1, 76), (1, 0.5, 73), (1.5, 0.5, 76), (2, 1, 79), (3, 1, 81)],
    [(0, 1.5, 77), (1.5, 0.5, 76), (2, 1, 74), (3, 1, 81)],
    [(0, 1.5, 79), (1.5, 0.5, 77), (2, 0.5, 74), (2.5, 0.5, 71), (3, 1, 74)],
]
B_MEL = [
    [(0, 1, 81), (1, 1, 84), (2, 2, 88)],
    [(0, 1.5, 86), (1.5, 0.5, 83), (2, 2, 79)],
    [(0, 0.5, 77), (0.5, 0.5, 81), (1, 1, 84), (2, 1, 86), (3, 1, 84)],
    [(0, 2.5, 83), (3, 0.5, 79), (3.5, 0.5, 81)],
    [(0, 1, 81), (1, 0.5, 84), (1.5, 1.5, 88), (3, 0.5, 86), (3.5, 0.5, 84)],
    [(0, 1.5, 83), (1.5, 0.5, 80), (2, 1, 76), (3, 1, 86)],
    [(0, 1.5, 84), (1.5, 0.5, 83), (2, 1, 81), (3, 1, 76)],
    [(0, 1, 78), (1, 1, 81), (2, 1, 79), (3, 1, 74)],
]

FORM = [("A", 0), ("B", 0), ("A", 1), ("B", 1)]   # (部分, 周回)


def t_of(beat):
    """拍(曲頭から) → 秒。16分の裏だけスウィングで遅らせる"""
    p = beat * 2.0                      # 8分単位
    i = np.floor(p)
    f = p - i
    w = np.where(f < 0.5, f * 2 * SWING, SWING + (f - 0.5) * 2 * (1 - SWING))
    return (i + w) / 2.0 * BEAT


def chords_at():
    """[(開始拍, 長さ拍, ルート音名, 種類)] を曲全体ぶん"""
    out = []
    for k, (part, _) in enumerate(FORM):
        bars = A_CH if part == "A" else B_CH
        for b, cs in enumerate(bars):
            base = (k * 8 + b) * 4
            step = 4 / len(cs)
            for j, (r, q) in enumerate(cs):
                out.append((base + j * step, step, r, q))
    return out


def _note(buf, beat, length, sig_fn):
    st = t_of(beat)
    d = t_of(beat + length) - st
    place(buf, sig_fn(d), ns(st))


def melody(n):
    lead, low = np.zeros(n), np.zeros(n)
    for k, (part, rnd) in enumerate(FORM):
        mel = A_MEL if part == "A" else B_MEL
        for b, bar in enumerate(mel):
            for beat, ln, m in bar:
                pos = (k * 8 + b) * 4 + beat

                def lead_sig(d, m=m):
                    dd = d + 0.06
                    f = vibrato(midi(m), dd, 0.15, 5.5, 0.18)
                    return pulse(f, dd, 0.25) * adsr(dd, 0.005, 0.08, 0.7, 0.06, gate=d * 0.92)
                _note(lead, pos, ln, lead_sig)
                if rnd == 1:   # 2周目は三角波で1オクターブ下を重ねる
                    _note(low, pos, ln, lambda d, m=m: triangle(midi(m - 12), d + 0.05)
                          * adsr(d + 0.05, 0.005, 0.1, 0.6, 0.05, gate=d * 0.9))
    lead = delay(lowpass(lead, 4500), 0.75 * BEAT, 0.25, 0.22)
    return lead * 0.30 + low * 0.16


def arp(n):
    buf = np.zeros(n)
    order = [0, 1, 2, 3, 2, 1]
    i = 0
    for st, ln, r, q in chords_at():
        tones = [60 + ROOT[r] + iv for iv in Q[q][1:]]          # ルート抜き(3・5・7・9)
        tones = [t - 12 if t > 79 else t for t in tones]
        tones = sorted(tones)[:4] + sorted(tones)[:max(0, 4 - len(tones))]
        for s in range(int(ln * 4)):
            m = tones[order[i % 6] % len(tones)]
            i += 1
            _note(buf, st + s * 0.25, 0.25,
                  lambda d, m=m: pulse(midi(m), 0.2, 0.125) * decay(0.2, 0.06, 0.003))
    return delay(lowpass(buf, 3500), 0.75 * BEAT, 0.3, 0.35) * 0.18


def bass(n):
    buf = np.zeros(n)
    ch = chords_at()
    for idx, (st, ln, r, q) in enumerate(ch):
        root = 36 + ROOT[r]
        nxt = 36 + ROOT[ch[(idx + 1) % len(ch)][2]]
        if ln == 4:
            pat = [(0, 0.45, 0), (1, 0.35, 12), (1.5, 0.3, 0), (2, 0.45, 7),
                   (3, 0.35, 12), (3.5, 0.3, nxt - 1 - root)]
        else:
            pat = [(0, 0.45, 0), (1, 0.35, 12)]
        for b, d, iv in pat:
            m = root + iv
            _note(buf, st + b, d, lambda dd, m=m: triangle(midi(m), dd + 0.02)
                  * adsr(dd + 0.02, 0.003, 0.08, 0.7, 0.03, gate=dd))
    return lowpass(buf, 2500) * 0.45


def drums(n, rng):
    kick = triangle(sweep(160, 45, 0.18), 0.18) * decay(0.18, 0.07)
    kick[: ns(0.01)] += lowpass(noise(0.01, rng), 2000) * np.linspace(0.3, 0, ns(0.01))
    snare = bandpass(noise(0.18, rng, rate=14000), 900, 6000) * decay(0.18, 0.06)
    snare += triangle(190, 0.18) * decay(0.18, 0.035) * 0.5
    hat = bandpass(noise(0.06, rng), 6000, 10000) * decay(0.06, 0.015)
    ohat = bandpass(noise(0.2, rng), 6000, 10000) * decay(0.2, 0.07)
    buf = np.zeros(n)
    total_bars = len(FORM) * 8
    for bar in range(total_bars):
        rnd = 1 if bar >= 16 else 0
        base = bar * 4
        for b in [0, 2.5]:
            place(buf, kick * 0.6, ns(t_of(base + b)))
        for b in [1, 3]:
            place(buf, snare * 0.45, ns(t_of(base + b)))
        hb = np.arange(0, 4, 0.25 if rnd else 0.5)
        for b in hb:
            on8 = (b * 2) % 2 == 1          # 8分の裏
            vol = 0.22 if on8 else (0.12 if b % 1 == 0 else 0.07)
            smp = ohat if (on8 and b == 3.5 and bar % 2 == 1) else hat
            place(buf, smp * vol, ns(t_of(base + b)))
        if bar % 8 == 7:                     # 8小節目の終わりに小さなフィル
            for b, v in [(3.5, 0.25), (3.75, 0.32)]:
                place(buf, snare * v, ns(t_of(base + b)))
    return lowpass(buf, 9000)


def render(rng):
    L = round(len(FORM) * 8 * BAR * SR)        # 3,024,000 サンプル
    n = L + ns(TAIL)
    mix = melody(n) + arp(n) + bass(n) + drums(n, rng)
    mix = highpass(mix, 30)
    out = mix[:L].copy()
    out[: n - L] += mix[L:]                    # 尾を頭に足し戻す
    return out
