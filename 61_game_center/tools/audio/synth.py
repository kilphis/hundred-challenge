"""合成の部品: 波形・エンベロープ・フィルタ・ディレイ・書き出し。

全部 44100Hz・モノラルの float64 配列で扱い、最後に write_wav で 16bit にする。
"""
import wave

import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100


def ns(dur):
    """秒 → サンプル数"""
    return int(round(dur * SR))


def midi(n):
    """MIDI ノート番号 → Hz (A4=69=440Hz)"""
    return 440.0 * 2.0 ** ((np.asarray(n, float) - 69) / 12)


def _freq(freq, n):
    f = np.asarray(freq, float)
    if f.ndim == 0:
        return np.full(n, float(f))
    if len(f) != n:
        raise ValueError(f"freq の長さ {len(f)} != {n}")
    return f


def _phase(freq, n):
    f = _freq(freq, n)
    inc = f / SR
    ph = np.concatenate([[0.0], np.cumsum(inc)[:-1]]) % 1.0
    return ph, inc


def _blep(t, dt):
    """PolyBLEP: 段差のまわりを丸めて折り返しノイズ(耳に痛い高域)を減らす"""
    y = np.zeros_like(t)
    m = t < dt
    x = t[m] / dt[m]
    y[m] = x + x - x * x - 1.0
    m = t > 1.0 - dt
    x = (t[m] - 1.0) / dt[m]
    y[m] = x * x + x + x + 1.0
    return y


def pulse(freq, dur, duty=0.25):
    """矩形波(デューティ 0.125 / 0.25 / 0.5)。直流分は引いてある"""
    n = ns(dur)
    t, dt = _phase(freq, n)
    y = np.where(t < duty, 1.0, -1.0)
    y += _blep(t, dt)
    y -= _blep((t + 1.0 - duty) % 1.0, dt)
    return y - (2 * duty - 1)


def triangle(freq, dur, steps=16):
    """三角波。steps を与えると 4bit 風の階段にする(基板の三角波の質感)"""
    n = ns(dur)
    t, _ = _phase(freq, n)
    y = 1.0 - 4.0 * np.abs(((t + 0.25) % 1.0) - 0.5)  # 0 から上がり始める
    if steps:
        h = (steps - 1) / 2
        y = np.round(y * h) / h
    return y


def noise(dur, rng, rate=None):
    """ホワイトノイズ。rate(Hz) を与えるとその速さで値を保持(ザラついた基板ノイズ)"""
    n = ns(dur)
    if rate is None:
        return rng.uniform(-1, 1, n)
    hold = max(1, int(SR / rate))
    v = rng.uniform(-1, 1, n // hold + 2)
    return np.repeat(v, hold)[:n]


def pink(n, rng):
    """ピンクノイズ(1/f)。FFT で白色を整形"""
    w = rng.standard_normal(n)
    spec = np.fft.rfft(w)
    f = np.fft.rfftfreq(n, 1 / SR)
    f[0] = f[1]
    spec /= np.sqrt(f)
    y = np.fft.irfft(spec, n)
    return y / np.max(np.abs(y))


# ---- 音程の動き -------------------------------------------------------------

def sweep(f0, f1, dur, curve="exp"):
    """f0 → f1 へ動く周波数の列"""
    n = ns(dur)
    x = np.linspace(0, 1, n, endpoint=False)
    if curve == "exp":
        return f0 * (f1 / f0) ** x
    return f0 + (f1 - f0) * x


def vibrato(freq, dur, depth=0.15, rate=5.5, delay=0.15):
    """depth は半音単位。delay 秒かけて深くなる"""
    n = ns(dur)
    tt = np.arange(n) / SR
    ramp = np.clip((tt - delay) / 0.15, 0, 1)
    return _freq(freq, n) * 2.0 ** (depth / 12 * np.sin(2 * np.pi * rate * tt) * ramp)


# ---- エンベロープ -----------------------------------------------------------

def adsr(dur, a=0.005, d=0.05, s=0.7, r=0.05, gate=None):
    """長さ dur の ADSR。gate(秒)で離す。gate 省略時は dur - r"""
    n = ns(dur)
    tt = np.arange(n) / SR
    gate = dur - r if gate is None else gate
    held = np.interp(tt, [0, a, a + d], [0, 1, s])
    lvl = float(np.interp(gate, [0, a, a + d], [0, 1, s]))
    rel = lvl * np.clip(1 - (tt - gate) / max(r, 1e-6), 0, 1)
    return np.where(tt < gate, held, rel)


def decay(dur, tau, attack=0.001):
    """指数減衰(打楽器・ベル)"""
    n = ns(dur)
    tt = np.arange(n) / SR
    return np.exp(-tt / tau) * np.clip(tt / max(attack, 1e-6), 0, 1)


# ---- フィルタ・効果 ---------------------------------------------------------

def lowpass(x, fc, order=2):
    return sosfilt(butter(order, fc, "low", fs=SR, output="sos"), x)


def highpass(x, fc, order=2):
    return sosfilt(butter(order, fc, "high", fs=SR, output="sos"), x)


def bandpass(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "band", fs=SR, output="sos"), x)


def delay(x, time, fb=0.3, mix=0.3):
    """フィードバックディレイ。返り値は元と同じ長さ(尾は呼ぶ側で余白を取る)"""
    d = ns(time)
    y = x.copy()
    for i in range(d, len(y), d):
        j = min(i + d, len(y))
        y[i:j] += fb * y[i - d:j - d]
    return x + mix * (y - x)


def place(buf, sig, start):
    """buf の start サンプル目から sig を足す(はみ出しは切る)"""
    start = int(round(start))
    if start >= len(buf):
        return
    end = min(len(buf), start + len(sig))
    buf[start:end] += sig[: end - start]


def fade_edges(x, fin=0.001, fout=0.005):
    """頭と尻のプチ音よけ。頭は 1ms だけ(すぐ鳴るように)"""
    x = x.copy()
    a, b = ns(fin), ns(fout)
    if a:
        x[:a] *= np.linspace(0, 1, a, endpoint=False)
    if b:
        x[-b:] *= np.linspace(1, 0, b)
    return x


def normalize(x, peak_db):
    p = np.max(np.abs(x))
    return x if p == 0 else x * (10 ** (peak_db / 20) / p)


def write_wav(path, x):
    path.parent.mkdir(parents=True, exist_ok=True)
    pcm = np.clip(np.round(x * 32767), -32768, 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def read_wav(path):
    with wave.open(str(path), "rb") as w:
        assert w.getnchannels() == 1 and w.getsampwidth() == 2 and w.getframerate() == SR
        return np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float) / 32768
