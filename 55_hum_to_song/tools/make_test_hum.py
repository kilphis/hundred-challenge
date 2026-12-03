"""確かめ用の「ニセ鼻歌」を作る: 30セント低く、揺れて、拍も少しずれる。
uv run tools/make_test_hum.py → out/test_hum.wav
"""
from pathlib import Path

import numpy as np
import soundfile as sf

SR = 22050
BPM = 96
DETUNE = -0.3
# (MIDI, 拍数) G長調のでたらめな旋律。None は休み
MELODY = [(67, 1), (69, 1), (71, 2), (74, 1), (72, 1), (71, 1), (69, 1),
          (67, 1), (67, 1), (64, 2), (66, 2), None,
          (69, 1), (71, 1), (72, 2), (71, 1), (69, 1), (67, 2),
          (66, 1), (64, 1), (66, 1), (69, 1), (67, 4)]

rng = np.random.default_rng(1)
beat = 60 / BPM
out = np.zeros(int(SR * 30))
t = 0.3
for item in MELODY:
    if item is None:
        t += beat
        continue
    m, beats = item
    dur = beats * beat * 0.88 + rng.normal(0, 0.03)
    n = int(dur * SR)
    tt = np.arange(n) / SR
    f = 440 * 2 ** ((m + DETUNE - 69 + 0.15 * np.sin(2 * np.pi * 5.5 * tt) + rng.normal(0, 0.05)) / 12)
    ph = 2 * np.pi * np.cumsum(f) / SR
    sig = sum(np.sin(k * ph) * a for k, a in enumerate([1, 0.5, 0.25, 0.12, 0.06], 1))
    env = np.clip(tt / 0.04, 0, 1) * np.clip((dur - tt) / 0.06, 0, 1)
    a = int((t + rng.normal(0, 0.02)) * SR)
    out[a:a + n] += sig * env
    t += beats * beat
out = out[:int((t + 0.5) * SR)]
out += rng.normal(0, 0.003, len(out))
Path("out").mkdir(exist_ok=True)
sf.write("out/test_hum.wav", out / np.max(np.abs(out)) * 0.8, SR)
print("out/test_hum.wav", f"{len(out) / SR:.1f}秒")
