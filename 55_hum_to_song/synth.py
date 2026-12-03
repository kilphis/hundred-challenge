"""Song を音(WAV)と MIDI にする。音色は numpy で手作り。"""
import librosa
import numpy as np
import pretty_midi
import soundfile as sf

import defs

SR = defs.SR_OUT
rng = np.random.default_rng(0)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def adsr(n, a, d, s, r, hold):
    """hold 秒持続してから r 秒で消える包絡。長さ n サンプル。"""
    t = np.arange(n) / SR
    env = np.where(t < a, t / a, s + (1 - s) * np.exp(-(t - a) / d))
    off = t > hold
    env[off] *= np.exp(-(t[off] - hold) / (r / 4))
    return env


def additive(freq, n, partials, vib=None):
    t = np.arange(n) / SR
    f = freq * np.ones(n)
    if vib:
        f = freq * 2 ** (vib[1] / 12 * np.sin(2 * np.pi * vib[0] * t) * np.clip(t / 0.25, 0, 1))
    phase = 2 * np.pi * np.cumsum(f) / SR
    out = np.zeros(n)
    for k, amp in enumerate(partials, 1):
        if freq * k > SR / 2.2:
            break
        if amp:
            out += amp * np.sin(k * phase)
    return out


def add(buf, at, sig):
    a = int(at * SR)
    b = min(len(buf), a + len(sig))
    if a < b:
        buf[a:b] += sig[:b - a]


def voice(m, dur, tone):
    a, d, s, r = tone.adsr
    n = int((dur + r) * SR)
    sig = sum(additive(hz(m) * det, n, tone.partials, tone.vib) for det in tone.detune)
    return sig * adsr(n, a, d, s, r, dur) * tone.gain


def echo(buf, sec, gain):
    out = buf.copy()
    for k in (1, 2, 3):
        d = int(k * sec * SR)
        if d < len(buf):
            out[d:] += buf[:-d] * gain ** k
    return out


def kick():
    t = np.arange(int(0.35 * SR)) / SR
    f = 45 + 80 * np.exp(-t / 0.04)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.12)


def snare():
    t = np.arange(int(0.2 * SR)) / SR
    noise = rng.standard_normal(len(t))
    return (0.7 * noise * np.exp(-t / 0.06) + 0.5 * np.sin(2 * np.pi * 185 * t) * np.exp(-t / 0.04)) * 0.6


def hat():
    t = np.arange(int(0.06 * SR)) / SR
    noise = np.diff(rng.standard_normal(len(t) + 1))   # 差分で高い音だけ残す
    return noise * np.exp(-t / 0.015) * 0.5


def clap():
    t = np.arange(int(0.2 * SR)) / SR
    env = sum(np.where(t >= d, np.exp(-(t - d) / w), 0) for d, w in ((0, 0.004), (0.011, 0.004), (0.022, 0.05)))
    return np.diff(rng.standard_normal(len(t) + 1)) * env * 0.5


def rim():
    t = np.arange(int(0.08 * SR)) / SR
    return (np.sin(2 * np.pi * 1700 * t) + 0.6 * np.sin(2 * np.pi * 520 * t)) * np.exp(-t / 0.012) * 0.7


def open_hat():
    t = np.arange(int(0.25 * SR)) / SR
    return np.diff(rng.standard_normal(len(t) + 1)) * np.exp(-t / 0.08) * 0.5


KIT = {"kick": kick, "snare": snare, "hat": hat, "clap": clap, "rim": rim, "open": open_hat}
GM_DRUM = {"kick": 36, "snare": 38, "hat": 42, "clap": 39, "rim": 37, "open": 46}


def render(song, hum=None, hum_t0=0.0):
    st, sty = song.step_sec, song.style
    total = song.steps * st + 1.0
    parts = {k: np.zeros(int(total * SR)) for k in sty.vol}
    for name, notes, tone in (("melody", song.melody, sty.melody_tone),
                              ("chord", song.comp, sty.chord_tone),
                              ("bass", song.bass, sty.bass_tone)):
        for n in notes:
            add(parts[name], n.start * st, voice(n.pitch, (n.end - n.start) * st, tone))
    if sty.echo:
        for name in ("melody", "chord"):
            parts[name] = echo(parts[name], sty.echo[0] * st, sty.echo[1])
    drum = {name: KIT[name]() for name in sty.drums}
    for s, name in song.drums:
        add(parts[name], s * st, drum[name])
    mix = sum(parts[k] * v for k, v in sty.vol.items())
    if hum is not None:
        h = librosa.resample(hum, orig_sr=defs.SR_IN, target_sr=SR)[int(hum_t0 * SR):]
        add(mix, 0.0, h / (np.max(np.abs(h)) + 1e-9) * defs.HUM_VOL)
    mix = np.tanh(mix * 1.2)
    return mix / (np.max(np.abs(mix)) + 1e-9) * 0.9


def write_wav(path, audio):
    sf.write(path, audio, SR)


def write_midi(path, song):
    st = song.step_sec
    pm = pretty_midi.PrettyMIDI(initial_tempo=song.bpm)
    def inst(prog, notes, vel):
        i = pretty_midi.Instrument(program=prog)
        for p, a, b in notes:
            i.notes.append(pretty_midi.Note(vel, int(p), a * st, b * st))
        pm.instruments.append(i)
    sty = song.style
    for notes, tone, vel in ((song.melody, sty.melody_tone, 100), (song.comp, sty.chord_tone, 60),
                             (song.bass, sty.bass_tone, 90)):
        inst(tone.gm, [(n.pitch, n.start, n.end) for n in notes], vel)
    dr = pretty_midi.Instrument(program=0, is_drum=True)
    for s, name in song.drums:
        dr.notes.append(pretty_midi.Note(90, GM_DRUM[name], s * st, (s + 1) * st))
    pm.instruments.append(dr)
    pm.write(path)
