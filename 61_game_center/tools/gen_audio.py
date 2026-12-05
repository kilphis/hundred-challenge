# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy", "scipy"]
# ///
"""効果音と BGM を合成して assets/sfx/, assets/bgm/ に WAV(16bit・モノラル・44100Hz)で書き出す。

    uv run tools/gen_audio.py

乱数の種は固定なので、何度実行しても同じ音になる。最後に長さ・ピーク・RMS と、
ループの継ぎ目(末尾 → 先頭のサンプル差)を表で出す。
"""
from pathlib import Path

import numpy as np

from audio import ambience, bgm
from audio.sfx import SFX
from audio.synth import SR, fade_edges, normalize, read_wav, write_wav

ROOT = Path(__file__).resolve().parent.parent
SEED = 61


def db(v):
    return 20 * np.log10(max(v, 1e-12))


def main():
    files = []
    for name, (fn, peak) in SFX.items():
        rng = np.random.default_rng([SEED, len(name), sum(map(ord, name))])
        x = normalize(fade_edges(fn(rng)), peak)
        p = ROOT / "assets/sfx" / f"{name}.wav"
        write_wav(p, x)
        files.append((p, False))

    x = normalize(bgm.render(np.random.default_rng([SEED, 1])), -6.0)
    p = ROOT / "assets/bgm/day.wav"
    write_wav(p, x)
    files.append((p, True))

    x = normalize(ambience.render(np.random.default_rng([SEED, 2])), -14.0)
    p = ROOT / "assets/bgm/ambience.wav"
    write_wav(p, x)
    files.append((p, True))

    report(files)


def report(files):
    print(f"{'file':<22}{'sec':>7}{'peak dB':>9}{'RMS dB':>8}   loop seam")
    for p, loop in files:
        y = read_wav(p)
        line = f"{p.parent.name + '/' + p.name:<22}{len(y) / SR:>7.3f}{db(np.max(np.abs(y))):>9.1f}{db(np.sqrt(np.mean(y ** 2))):>8.1f}"
        if loop:
            seam = abs(y[0] - y[-1])
            adj = np.abs(np.diff(y))
            line += (f"   |end-start|={seam:.5f}  隣どうしの差: 中央値 {np.median(adj):.5f}"
                     f" / 99.9% {np.percentile(adj, 99.9):.5f}")
        else:
            line += f"   head={abs(y[0]):.4f}, 最初の 5ms で {db(np.max(np.abs(y[:220]))):.1f} dB"
        print(line)


if __name__ == "__main__":
    main()
