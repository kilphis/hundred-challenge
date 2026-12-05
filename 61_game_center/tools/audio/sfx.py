"""効果音 11 個。各関数は float 配列を返す(正規化・端の処理は gen_audio.py 側)。"""
import numpy as np

from .synth import (SR, adsr, bandpass, decay, highpass, lowpass, midi, noise,
                    ns, place, pulse, sweep, triangle, vibrato)


def _buf(dur):
    return np.zeros(ns(dur))


def coin(rng):
    """0.15s: 短い高音 → 4度上で少し伸ばす"""
    x = _buf(0.15)
    place(x, pulse(midi(83), 0.04, 0.25) * 0.9, 0)
    place(x, pulse(midi(88), 0.11, 0.25) * decay(0.11, 0.045), ns(0.04))
    return lowpass(x, 6000)


def click(rng):
    """0.05s: 下がる短いピッ + ごく小さなノイズ"""
    x = pulse(sweep(1800, 900, 0.05), 0.05, 0.5) * decay(0.05, 0.012)
    x += noise(0.05, rng) * decay(0.05, 0.004) * 0.25
    return lowpass(x, 5000)


def register(rng):
    """0.6s: カシャ(ノイズ) → 上がる速いアルペジオ → チャリーンと揺れて残る"""
    x = _buf(0.6)
    place(x, bandpass(noise(0.05, rng), 1500, 5000) * decay(0.05, 0.012) * 0.8, 0)
    for i, m in enumerate([88, 92, 95, 100]):
        place(x, pulse(midi(m), 0.06, 0.125) * decay(0.06, 0.03) * 0.5, ns(0.015 + i * 0.03))
    d = 0.46
    tt = np.arange(ns(d)) / SR
    trem = 0.75 + 0.25 * np.sin(2 * np.pi * 17 * tt)
    ring = pulse(midi(88), d, 0.125) * 0.5 + pulse(midi(95), d, 0.125) * 0.35
    place(x, ring * decay(d, 0.2) * trem, ns(0.13))
    return lowpass(x, 6500)


def build(rng):
    """0.3s: 低いドスン(三角波の下降 + こもったノイズ)と、小さなきしみ"""
    x = _buf(0.3)
    place(x, triangle(sweep(120, 40, 0.2), 0.2) * decay(0.2, 0.06), 0)
    place(x, lowpass(noise(0.12, rng), 400) * decay(0.12, 0.03) * 1.2, 0)
    d = 0.15
    tt = np.arange(ns(d)) / SR
    f = 560 + 70 * np.sin(2 * np.pi * 23 * tt) + 40 * np.sin(2 * np.pi * 61 * tt)
    creak = pulse(f, d, 0.125) * np.sin(np.pi * tt / d) ** 2 * 0.12
    place(x, lowpass(creak, 2500), ns(0.13))
    return x


def sell(rng):
    """0.3s: 上昇スイープを逆回しにした形。高 → 低へ階段状に下がり、音量はふくらんで切れる"""
    d = 0.3
    n = ns(d)
    f = sweep(1500, 350, d)
    step = ns(0.015)  # 15ms ごとに音程を止めて階段にする
    f = np.repeat(f[::step], step)[:n]
    env = np.interp(np.arange(n) / SR, [0, 0.27, 0.3], [0.35, 1.0, 0.0])
    return lowpass(pulse(f, d, 0.25) * env, 5000)


def error(rng):
    """0.3s: 濁ったブー × 2"""
    x = _buf(0.3)
    for st, d in [(0.0, 0.11), (0.165, 0.13)]:
        b = pulse(120, d, 0.5) + 0.7 * pulse(127, d, 0.25)
        place(x, b * adsr(d, 0.003, 0.02, 0.85, 0.015), ns(st))
    return lowpass(x, 1500)


def win(rng):
    """1.2s: ド ミ ソ ド と駆け上がって、ミを伸ばす和音 + きらきら"""
    x = _buf(1.2)
    for i, m in enumerate([72, 76, 79, 84]):
        place(x, pulse(midi(m), 0.07, 0.25) * adsr(0.07, 0.002, 0.02, 0.8, 0.01) * 0.6, ns(i * 0.07))
    st, d = 0.28, 0.92
    env = adsr(d, 0.004, 0.1, 0.7, 0.35)
    place(x, pulse(vibrato(midi(88), d, 0.2, 6, 0.12), d, 0.25) * env * 0.55, ns(st))
    place(x, pulse(midi(84), d, 0.5) * env * 0.25, ns(st))
    place(x, triangle(midi(48), d) * adsr(d, 0.004, 0.2, 0.6, 0.3) * 0.7, ns(st))
    for i, m in enumerate([96, 100, 103, 108, 103, 108]):
        place(x, pulse(midi(m), 0.05, 0.125) * decay(0.05, 0.02) * 0.18, ns(st + 0.1 + i * 0.05))
    return lowpass(x, 6000)


def lose(rng):
    """0.5s: 下がる2音。2音目は最後にさらにずり落ちる"""
    x = _buf(0.5)
    place(x, pulse(midi(67), 0.18, 0.25) * adsr(0.18, 0.003, 0.05, 0.7, 0.03) * 0.7, 0)
    place(x, triangle(midi(55), 0.18) * adsr(0.18, 0.003, 0.05, 0.6, 0.03) * 0.4, 0)
    d = 0.3
    n = ns(d)
    tt = np.arange(n) / SR
    f = midi(62) * 2 ** (-np.clip((tt - 0.12) / 0.18, 0, 1) * 2 / 12)
    f = vibrato(f, d, 0.25, 7, 0.05)
    env = adsr(d, 0.003, 0.05, 0.75, 0.12)
    place(x, pulse(f, d, 0.25) * env * 0.7, ns(0.2))
    place(x, triangle(f / 2, d) * env * 0.4, ns(0.2))
    return lowpass(x, 4000)


def chime(rng):
    """2s: 閉店のピンポンパンポーン。下がる4音のベル(三角波 + 頭だけ倍音)"""
    x = _buf(2.0)
    for i, m in enumerate([84, 81, 77, 72]):
        st = i * 0.4
        d = 2.0 - st
        tail = 0.45 if i < 3 else 0.6
        bell = triangle(midi(m), d, steps=None) * decay(d, tail, 0.004)
        bell += pulse(midi(m + 12), d, 0.125) * decay(d, 0.05) * 0.15
        place(x, bell, ns(st))
    return lowpass(x, 5000)


def fanfare(rng):
    """1.5s: タタタ・ターン・タ・ターーン。主旋律 + 3度下のハモり + 三角波ベース + 最後にスネアのロール"""
    x = _buf(1.5)
    notes = [(0.0, 0.09, 67), (0.11, 0.09, 67), (0.22, 0.09, 67),
             (0.33, 0.3, 72), (0.66, 0.14, 76), (0.82, 0.68, 79)]
    harm = {67: 64, 72: 67, 76: 72, 79: 76}
    for st, d, m in notes:
        env = adsr(d, 0.003, 0.05, 0.75, min(0.25, d * 0.4))
        f = vibrato(midi(m), d, 0.2, 6, 0.15)
        place(x, pulse(f, d, 0.25) * env * 0.5, ns(st))
        place(x, pulse(midi(harm[m]), d, 0.5) * env * 0.22, ns(st))
    place(x, triangle(midi(43), 0.33) * adsr(0.33, 0.003, 0.05, 0.6, 0.05) * 0.6, 0)
    place(x, triangle(midi(48), 1.17) * adsr(1.17, 0.003, 0.2, 0.6, 0.4) * 0.6, ns(0.33))
    for i in range(4):
        sn = bandpass(noise(0.08, rng, rate=12000), 800, 6000) * decay(0.08, 0.025)
        place(x, sn * (0.25 + 0.08 * i), ns(0.66 + i * 0.04))
    cym = highpass(noise(0.6, rng), 5000) * decay(0.6, 0.18) * 0.12
    place(x, cym, ns(0.82))
    return lowpass(x, 6500)


def angry(rng):
    """0.4s: 低いブ・ブーー(下降)"""
    x = _buf(0.4)
    d1 = 0.09
    place(x, (pulse(150, d1, 0.5) + 0.6 * pulse(158, d1, 0.25)) * adsr(d1, 0.003, 0.02, 0.9, 0.015), 0)
    d2 = 0.28
    f = sweep(145, 85, d2)
    b = pulse(f, d2, 0.5) + 0.6 * pulse(f * 1.055, d2, 0.25)
    place(x, b * adsr(d2, 0.003, 0.03, 0.85, 0.05), ns(0.12))
    return lowpass(x, 1800)


# ファイル名 → (関数, ピーク dBFS)。クリックは何度も鳴るので少し小さめ
SFX = {
    "coin": (coin, -1.0),
    "click": (click, -3.0),
    "register": (register, -1.0),
    "build": (build, -1.0),
    "sell": (sell, -1.0),
    "error": (error, -1.0),
    "win": (win, -1.0),
    "lose": (lose, -1.0),
    "chime": (chime, -1.0),
    "fanfare": (fanfare, -1.0),
    "angry": (angry, -1.0),
}
