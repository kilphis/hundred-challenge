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


def freq_curve(freq, n, vib=None, bend=None):
    t = np.arange(n) / SR
    semi = np.zeros(n)
    if vib:
        semi += vib[1] * np.sin(2 * np.pi * vib[0] * t) * np.clip(t / 0.25, 0, 1)
    if bend:
        semi -= bend[0] * np.exp(-t / bend[1])     # 下からしゃくり上げる
    return freq * 2 ** (semi / 12)


def additive(freq, n, partials, vib=None, bend=None):
    f = freq_curve(freq, n, vib, bend)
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


def lowpass(x, k):
    return np.convolve(x, np.ones(k) / k, mode="same")


def voice(m, dur, tone):
    a, d, s, r = tone.adsr
    n = int((dur + r) * SR)
    sig = sum(additive(hz(m) * det, n, tone.partials, tone.vib, tone.bend) for det in tone.detune)
    if tone.breath:   # 音の高さのまわりにだけ散らばる雑音 = 息
        f = freq_curve(hz(m), n, tone.vib, tone.bend)
        sig += tone.breath * lowpass(rng.standard_normal(n), 30) * 3 * np.sin(2 * np.pi * np.cumsum(f) / SR)
    sig = sig * adsr(n, a, d, s, r, dur)
    if tone.click:    # 撥が皮と糸に当たる瞬間
        t = np.arange(min(n, int(0.03 * SR))) / SR
        sig[:len(t)] += tone.click * np.diff(rng.standard_normal(len(t) + 1)) * np.exp(-t / 0.004)
    return sig * tone.gain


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


# ---- 鳴り物(歌舞伎) ----
def odaiko():      # 大太鼓「ドン」: 低く長く、少し下がる
    t = np.arange(int(0.9 * SR)) / SR
    f = 62 + 30 * np.exp(-t / 0.08)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.35)
    skin = lowpass(rng.standard_normal(len(t)), 40) * np.exp(-t / 0.03)
    return body + 2.0 * skin


def kan():         # 大鼓「カン」: 乾いて甲高い
    t = np.arange(int(0.15 * SR)) / SR
    tone = np.sin(2 * np.pi * 1150 * t) + 0.5 * np.sin(2 * np.pi * 2600 * t)
    return (0.6 * tone + np.diff(rng.standard_normal(len(t) + 1))) * np.exp(-t / 0.018) * 0.6


def tsuzumi():     # 小鼓「ポン」: 中が空洞の丸い音、少し上ずってから下がる
    t = np.arange(int(0.4 * SR)) / SR
    f = 330 + 140 * np.exp(-t / 0.03) - 40 * t
    return (np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.3 * np.sin(2 * np.pi * 2.02 * np.cumsum(f) / SR)) \
        * np.exp(-t / 0.12) * 0.8


def shime():       # 締太鼓「テン」: 張りの強い小さな太鼓
    t = np.arange(int(0.12 * SR)) / SR
    return (np.sin(2 * np.pi * 420 * t) * 0.8 + 0.4 * rng.standard_normal(len(t))) * np.exp(-t / 0.025) * 0.6


def hyoshigi():    # 拍子木「チョン」: 堅い木を打ち合わせる
    t = np.arange(int(0.25 * SR)) / SR
    wood = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / w)
               for f, a, w in ((1850, 1.0, 0.06), (2950, 0.6, 0.03), (4700, 0.3, 0.015)))
    return (wood + np.diff(rng.standard_normal(len(t) + 1)) * np.exp(-t / 0.002)) * 0.6


KIT = {"kick": kick, "snare": snare, "hat": hat, "clap": clap, "rim": rim, "open": open_hat,
       "odaiko": odaiko, "kan": kan, "tsuzumi": tsuzumi, "shime": shime, "hyoshigi": hyoshigi}
GM_DRUM = {"kick": 36, "snare": 38, "hat": 42, "clap": 39, "rim": 37, "open": 46,
           "odaiko": 35, "kan": 62, "tsuzumi": 61, "shime": 50, "hyoshigi": 76}


def render(song, hum=None, hum_t0=0.0):
    st, sty = song.step_sec, song.style
    total = song.steps * st + 1.0
    parts = {k: np.zeros(int(total * SR)) for k in sty.vol}
    for name, notes, tone, shift in (("melody", song.melody, sty.melody_tone, sty.melody_shift),
                                     ("chord", song.comp, sty.chord_tone, 0),
                                     ("bass", song.bass, sty.bass_tone, 0)):
        for n in notes:
            add(parts[name], n.start * st, voice(n.pitch + shift, (n.end - n.start) * st, tone))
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
    for notes, tone, vel, shift in ((song.melody, sty.melody_tone, 100, sty.melody_shift),
                                    (song.comp, sty.chord_tone, 60, 0), (song.bass, sty.bass_tone, 90, 0)):
        inst(tone.gm, [(n.pitch + shift, n.start, n.end) for n in notes], vel)
    dr = pretty_midi.Instrument(program=0, is_drum=True)
    for s, name in song.drums:
        dr.notes.append(pretty_midi.Note(90, GM_DRUM[name], s * st, (s + 1) * st))
    pm.instruments.append(dr)
    pm.write(path)
