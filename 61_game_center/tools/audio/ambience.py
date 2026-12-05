"""ambience.wav: 約20秒ループ。遠くの筐体のピコピコ + 帯域を絞ったざわめき。

継ぎ目: L + XF 秒ぶん描いて、末尾 XF 秒を頭の XF 秒に等パワーでクロスフェードする。
"""
import numpy as np

from .synth import (SR, adsr, bandpass, delay, lowpass, midi, ns, pink, place,
                    pulse)

L_SEC = 20.0
XF = 2.0
PENTA = [0, 2, 4, 7, 9]


def _blips(n, rng):
    buf = np.zeros(n)
    t = 0.0
    while t < L_SEC + XF - 0.5:
        t += rng.uniform(0.2, 0.9)
        base = 60 + int(rng.integers(0, 4)) * 7          # 筐体ごとに高さが違う
        duty = float(rng.choice([0.125, 0.25, 0.5]))
        vol = rng.uniform(0.04, 0.18)
        step = rng.uniform(0.045, 0.09)
        k = int(rng.integers(2, 7))
        for j in range(k):
            m = base + PENTA[int(rng.integers(0, 5))] + 12 * int(rng.integers(0, 2))
            d = step * 0.8
            sig = pulse(midi(m), d, duty) * adsr(d, 0.002, 0.02, 0.6, 0.02)
            place(buf, sig * vol, ns(t + j * step))
    buf = lowpass(buf, 2200)                           # 遠い = こもる
    buf = delay(buf, 0.23, 0.35, 0.4)
    return delay(buf, 0.37, 0.3, 0.3)


def _murmur(n, rng):
    x = bandpass(pink(n, rng), 250, 1400)
    # ゆっくり揺れる音量(0.7 秒ごとの乱数をなめらかにつなぐ)
    pts = rng.uniform(0.55, 1.0, int(n / SR / 0.7) + 2)
    tt = np.arange(n) / SR / 0.7
    env = np.interp(tt, np.arange(len(pts)), pts)
    env = lowpass(env, 2.0, order=1)
    return x / np.max(np.abs(x)) * env


def render(rng):
    L, X = ns(L_SEC), ns(XF)
    n = L + X
    mix = _murmur(n, rng) * 0.6 + _blips(n, rng) * 1.0
    th = np.linspace(0, np.pi / 2, X, endpoint=False)
    out = mix[:L].copy()
    out[:X] = mix[:X] * np.sin(th) + mix[L:L + X] * np.cos(th)
    return out
