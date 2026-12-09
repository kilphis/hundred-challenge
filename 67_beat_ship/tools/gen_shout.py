# /// script
# requires-python = ">=3.11"
# dependencies = ["lupa", "numpy"]
# ///
"""出港の掛け声と着港の歓声を VOICEVOX に言わせて vocal/shout/*.wav を作る。

VOICEVOX.app を開いたまま:  uv run tools/gen_shout.py
言葉・間・声の人は defs.lua の D.shout から読む。
"""
import io
import wave

import numpy as np
from lupa import LuaRuntime

from gen_vocal import OUT, ROOT, api, save

rng = np.random.default_rng(67)


def talk(text, speaker, sr, speed, pitch, hold=0.0):
    """一言。hold > 0 なら最後の母音をその秒数まで伸ばす"""
    q = api("/audio_query", {}, text=text, speaker=speaker)
    q.update(speedScale=speed, pitchScale=pitch, intonationScale=1.7,
             prePhonemeLength=0.0, postPhonemeLength=0.05, outputSamplingRate=sr, outputStereo=False)
    if hold:
        q["accent_phrases"][-1]["moras"][-1]["vowel_length"] = hold
    with wave.open(io.BytesIO(api("/synthesis", q, speaker=speaker))) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(np.float64) / 32768
    return x / max(np.abs(x).max(), 1e-9)


def add(dst, src, at, gain=1.0):
    if at < len(dst):
        n = min(len(src), len(dst) - at)
        dst[at:at + n] += src[:n] * gain


def stretch(x, ratio):
    """速さごと高さを変える。同じ声を別の人に聞かせる"""
    return np.interp(np.arange(0, len(x) - 1, ratio), np.arange(len(x)), x)


def room(x, sr):
    out = x.copy()
    for sec, g in ((0.047, 0.35), (0.089, 0.24), (0.137, 0.16)):
        add(out, x, int(sec * sr), g)
    return out


def depart(S, line, sr):
    """音頭「出港だー!」のあと、answerAt 秒から大勢が「おー!」と返す"""
    buf = np.zeros(int((S.answerAt + S.answerDur) * sr))
    add(buf, talk(line.call, S.caller, sr, 0.95, 0.02, hold=0.35), 0)
    for i in range(10):
        speaker = S.crowd[i % len(S.crowd) + 1]
        x = talk(line.answer, speaker, sr, 1.0, float(rng.uniform(-0.02, 0.06)), hold=0.5)
        x = stretch(x, float(rng.uniform(0.92, 1.09)))
        add(buf, x, int((S.answerAt + rng.uniform(0, 0.07)) * sr), 0.34)
    return room(buf, sr)


def claps(n, sr):
    buf = np.zeros(n)
    t = np.arange(int(0.025 * sr)) / sr
    for at in rng.uniform(0.15, n / sr - 0.4, int(n / sr * 28)):
        noise = np.diff(rng.uniform(-1, 1, len(t) + 1))
        add(buf, noise * np.exp(-t / 0.005), int(at * sr), float(rng.uniform(0.04, 0.13)))
    return buf


def whistle(sr, lo, hi, dur):
    t = np.arange(int(dur * sr)) / sr
    k = t / dur
    f = lo + (hi - lo) * np.minimum(1, k * 3) - (hi - lo) * 0.35 * np.maximum(0, k - 0.7) / 0.3
    env = np.minimum(1, np.minimum(k / 0.08, (1 - k) / 0.2))
    return np.sin(2 * np.pi * np.cumsum(f) / sr) * env


def cheer(S, sr):
    """いっせいに沸いて、ばらばらの声が続き、拍手と指笛が混じる"""
    n = int(S.cheerDur * sr)
    buf = np.zeros(n)
    words, who = list(S.cheers.values()), list(S.crowd.values())
    for i in range(30):
        first = i < 12  # 最初の12人はそろって声を上げる
        x = talk(words[i % len(words)], who[i % len(who)], sr, float(rng.uniform(0.85, 1.1)),
                 float(rng.uniform(0.0, 0.1)), hold=float(rng.uniform(0.6, 1.3)))
        x = stretch(x, float(rng.uniform(0.9, 1.18)))
        at = rng.uniform(0, 0.18) if first else rng.uniform(0.3, S.cheerDur - 1.6)
        add(buf, x, int(at * sr), 0.3 if first else float(rng.uniform(0.12, 0.28)))
    buf = room(buf, sr) + claps(n, sr)
    for at, lo, hi in ((0.7, 1500, 2600), (2.3, 1700, 2900), (2.65, 1600, 2400)):
        add(buf, whistle(sr, lo, hi, 0.45), int(at * sr), 0.12)
    fade = int(1.2 * sr)
    buf[-fade:] *= np.linspace(1, 0, fade)
    return np.tanh(buf / np.abs(buf).max() * 1.8)  # 山を丸めて全体を厚くする


def main():
    D = LuaRuntime().execute((ROOT / "defs.lua").read_text())
    S, sr = D.shout, D.sampleRate
    import gen_vocal
    gen_vocal.SR = sr
    out = OUT / "shout"
    out.mkdir(parents=True, exist_ok=True)
    for sid, line in S.lines.items():
        save(out / f"depart_{sid}.wav", depart(S, line, sr), 0.9)
    save(out / "arrive.wav", cheer(S, sr), 0.95)


if __name__ == "__main__":
    main()
