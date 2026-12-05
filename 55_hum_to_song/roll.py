"""聞き取った音程の線と、揃えた音符・コードを1枚の図にする。"""
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np

import defs
from analyze import NAMES

plt.rcParams["font.family"] = ["Hiragino Sans", "sans-serif"]


def draw(track, song, path):
    st = song.step_sec
    fig, ax = plt.subplots(figsize=(max(8, song.steps * st * 1.2), 4.5), dpi=110)
    # 小節線・拍線
    bar = defs.BEATS_PER_BAR * defs.STEPS_PER_BEAT
    for s in range(0, song.steps + 1, defs.STEPS_PER_BEAT):
        ax.axvline(s * st, color="#bbb" if s % bar else "#666", lw=0.6 if s % bar else 1.0, zorder=0)
    # 生の音程(ずれを引いたあと)
    ax.plot(track.times - track.t0, track.midi_curve, color="#999", lw=1.2, label="聞き取った音程")
    # 揃えた音符
    for n in song.melody:
        ax.add_patch(plt.Rectangle((n.start * st, n.pitch - 0.4), (n.end - n.start) * st, 0.8,
                                   color="#e0603a", alpha=0.85))
    ps = [n.pitch for n in song.melody]
    lo, hi = min(ps) - 3, max(ps) + 4
    for c in song.chords:
        ax.text(c.start * st + 0.05, hi - 0.6, f"{c.name}\n{c.roman}", va="top", fontsize=10,
                color="#2a5db0")
    scale = song.scale or track.scale()
    for p in range(int(lo), int(hi) + 1):
        if p % 12 in scale:
            ax.axhspan(p - 0.5, p + 0.5, color="#f3f0e8", zorder=-1)
    ax.set_yticks(range(int(lo), int(hi) + 1))
    ax.set_yticklabels([f"{NAMES[p % 12]}{p // 12 - 1}" for p in range(int(lo), int(hi) + 1)], fontsize=7)
    ax.set_ylim(lo, hi)
    ax.set_xlim(-0.2, song.steps * st + 0.2)
    ax.set_xlabel("秒(1拍目から)")
    ax.set_title(f"調 {track.key_name} / {song.bpm:.0f} BPM / ずれ {track.tuning * 100:+.0f} セント")
    ax.legend(loc="lower right", fontsize=8)
    fig.tight_layout()
    fig.savefig(path)
    plt.close(fig)
