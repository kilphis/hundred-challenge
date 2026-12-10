"""しゃべる声(macOS say)を、旋律の高さと長さに合わせて歌にする試作(WORLD で基本周波数を差し替える)。
実行: uv run --with pyworld --with soundfile --with numpy tools/speech_sing.py [声の名前]
"""
import warnings; warnings.simplefilter("ignore")
import subprocess, sys, tempfile, os
import numpy as np, soundfile as sf, pyworld as pw

SR = 22050
BEAT = 60 / 104
VOICE = sys.argv[1] if len(sys.argv) > 1 else "Fred"
OCT = -12  # 低い男声に下げる(旋律は A4 付近)
NOTES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}

def hz(n):
    m = 12 * (int(n[-1]) + 1) + NOTES[n[0]] + OCT
    return 440 * 2 ** ((m - 69) / 12)

# 音節ごとの綴り(発音が出やすい綴り, 音価)。旋律は defs.py の TUNES verse 1行目
VERSE = [("what", "A4", .5), ("shall", "A4", .25), ("we", "A4", .25), ("do", "A4", .5), ("with", "A4", .25), ("the", "A4", .25),
         ("drunk", "A4", .5), ("en", "D4", .5), ("sail", "F4", .5), ("or", "A4", .5)]

def say(word):
    with tempfile.TemporaryDirectory() as d:
        p = os.path.join(d, "a.wav")
        subprocess.run(["say", "-v", VOICE, "-o", p, "--data-format=LEF32@%d" % SR, word], check=True)
        x, _ = sf.read(p)
    x = x.astype(np.float64)
    idx = np.where(np.abs(x) > 0.02 * np.abs(x).max())[0]
    return x[idx[0]:idx[-1] + 1]

def sing(word, note, beats, vib=0.0):
    x = say(word)
    f0, t = pw.harvest(x, SR, f0_floor=60, f0_ceil=400)
    sp = pw.cheaptrick(x, f0, t, SR)
    ap = pw.d4c(x, f0, t, SR)
    n = len(f0)
    voiced = f0 > 0
    # 最も長い有声区間 = 母音。ここを引き延ばす
    best, cur, s = (0, 0), 0, 0
    for i in range(n):
        if voiced[i]:
            if cur == 0: s = i
            cur += 1
            if cur > best[1] - best[0]: best = (s, i + 1)
        else: cur = 0
    a, b = best
    if b - a < 3: a, b = 0, n
    fp = 0.005
    want = int(beats * BEAT / fp)
    extra = max(0, want - n)
    mid = a + (b - a) // 2
    order = list(range(0, mid)) + [mid] * extra + list(range(mid, n))
    sp2, ap2 = sp[order], ap[order]
    m = len(order)
    tt = np.arange(m) * fp
    f = np.full(m, hz(note))
    f *= 2 ** (vib * np.sin(2 * np.pi * 5.5 * tt) / 12)
    # 音の頭は少し下から入る
    k = min(m, 6); f[:k] *= np.linspace(0.94, 1, k)
    y = pw.synthesize(f, sp2, ap2, SR, fp * 1000)  # frame_period はミリ秒
    y = y[:int(beats * BEAT * SR)] if len(y) > beats * BEAT * SR else np.pad(y, (0, int(beats * BEAT * SR) - len(y)))
    return y

def line(notes, detune=0.0, jitter=0.0):
    out = [sing(w, n, b, vib=0.15) for w, n, b in notes]
    y = np.concatenate(out)
    return y / np.abs(y).max() * 0.6

def crowd(y, n=5, seed=0):
    """同じ歌を、音程と入りを少しずつずらして重ねて大勢にする"""
    rng = np.random.default_rng(seed)
    out = np.zeros(len(y) + SR // 5)
    for k in range(n):
        cents = rng.uniform(-25, 25)
        r = 2 ** (cents / 1200)
        z = np.interp(np.arange(0, len(y) - 1, r), np.arange(len(y)), y)  # 速度ごと音程が動く(わずかなので許す)
        d = int(rng.uniform(0, 0.06) * SR)
        out[d:d + len(z)] += z / n ** 0.5
    return out / np.abs(out).max() * 0.6

if __name__ == "__main__":
    y = line(VERSE)
    sf.write("shots/speech_sing_%s.wav" % VOICE, y, SR)
    sf.write("shots/speech_sing_%s_crowd.wav" % VOICE, crowd(y), SR)
    f0, _ = pw.harvest(y, SR, f0_floor=60, f0_ceil=400)
    seg = len(f0) // 10
    print(VOICE, "高さの中央値(Hz):", [int(np.median(f0[i * seg:(i + 1) * seg][f0[i * seg:(i + 1) * seg] > 0])) if (f0[i * seg:(i + 1) * seg] > 0).any() else 0 for i in range(10)])
