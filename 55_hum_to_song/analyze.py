"""鼻歌の録音 → 音程の線 → 音符の列 → 調・テンポ → 格子に揃えた音符。"""
from dataclasses import dataclass

import librosa
import numpy as np
from scipy.signal import medfilt

import defs

# Krumhansl の調のプロファイル(主音から12半音ぶんの「よく出る度合い」)
KK_MAJOR = np.array([6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88])
KK_MINOR = np.array([6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17])
MAJOR_SCALE = [0, 2, 4, 5, 7, 9, 11]
MINOR_SCALE = [0, 2, 3, 5, 7, 8, 10]
NAMES = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]


@dataclass
class Note:
    start: float      # 秒(生) / 格子のマス(揃えたあと)
    end: float
    pitch: float      # MIDI 番号(生は小数、揃えたあとは整数)


@dataclass
class Track:
    y: np.ndarray            # 録音
    times: np.ndarray        # 各フレームの時刻
    midi_curve: np.ndarray   # 音程の線(無声は nan)
    tuning: float            # 全体のずれ(半音)
    raw: list                # 切り出した音符(秒)
    bpm: float
    t0: float                # 1拍目の時刻
    tonic: int               # 主音 0..11
    mode: str                # "major" / "minor"
    notes: list              # 格子に揃えた音符(マス)

    @property
    def key_name(self):
        return NAMES[self.tonic] + ("" if self.mode == "major" else "m")

    def scale(self):
        base = MAJOR_SCALE if self.mode == "major" else MINOR_SCALE
        return [(self.tonic + s) % 12 for s in base]


def pitch_curve(y, sr):
    f0, voiced, _ = librosa.pyin(y, sr=sr, hop_length=defs.HOP,
                                 fmin=librosa.note_to_hz(defs.FMIN),
                                 fmax=librosa.note_to_hz(defs.FMAX))
    midi = librosa.hz_to_midi(f0)
    midi[~voiced] = np.nan
    times = librosa.times_like(midi, sr=sr, hop_length=defs.HOP)
    return times, midi


def remove_tuning(midi):
    """歌い手全体の「ずれ」(例: みんな30セント低い)を測って引く。"""
    v = midi[~np.isnan(midi)]
    if len(v) == 0:
        return midi, 0.0
    # 半音の端数を円の上で平均する(-0.5 と 0.5 が同じになるように)
    ang = 2 * np.pi * (v - np.round(v))
    tuning = float(np.angle(np.mean(np.exp(1j * ang))) / (2 * np.pi))
    return midi - tuning, tuning


def smooth(midi):
    out = midi.copy()
    ok = ~np.isnan(midi)
    # 声のある区間ごとに中央値でならす
    idx = np.flatnonzero(np.diff(np.r_[0, ok.astype(int), 0]))
    for a, b in zip(idx[::2], idx[1::2]):
        if b - a >= defs.MEDIAN_FRAMES:
            out[a:b] = medfilt(midi[a:b], defs.MEDIAN_FRAMES)
    return out


def segment(times, midi, onset_frames, rms):
    """音程の線を、無声・音程の跳び・発音の頭で区切って音符にする。"""
    onsets = set(int(f) for f in onset_frames)
    notes, cur, away = [], [], 0
    min_frames = defs.MIN_NOTE_SEC / (times[1] - times[0])

    def close(end_i):
        if len(cur) >= min_frames:
            notes.append(Note(times[cur[0]], times[end_i], float(np.median(midi[cur]))))

    for i, m in enumerate(midi):
        if np.isnan(m):
            if cur:
                close(i)
            cur, away = [], 0
            continue
        if cur:
            center = np.median(midi[cur[-15:]])
            away = away + 1 if abs(m - center) > defs.SPLIT_SEMITONE else 0
            if away >= defs.SPLIT_FRAMES:          # 音が移った
                back = cur[-(away - 1):] if away > 1 else []
                cur = cur[:len(cur) - len(back)]
                close(cur[-1] + 1)
                cur, away = back, 0
            elif (i in onsets and len(cur) >= min_frames     # 同じ高さで言い直した
                  and rms[max(0, i - 6):i].min() < defs.REATTACK_DIP * rms[i:i + 4].max()):
                close(i)
                cur = []
        cur.append(i)
    if cur:
        close(len(midi) - 1)
    return notes


def estimate_tempo(y, sr, bpm=None):
    env = librosa.onset.onset_strength(y=y, sr=sr, hop_length=defs.HOP)
    if bpm is None:
        bpm = float(librosa.feature.tempo(onset_envelope=env, sr=sr, hop_length=defs.HOP)[0])
        lo, hi = defs.BPM_RANGE
        while bpm < lo:
            bpm *= 2
        while bpm > hi:
            bpm /= 2
    onset_frames = librosa.onset.onset_detect(onset_envelope=env, sr=sr, hop_length=defs.HOP)
    return bpm, onset_frames


def estimate_key(notes):
    hist = np.zeros(12)
    for n in notes:
        hist[int(round(n.pitch)) % 12] += n.end - n.start
    best = (-2, 0, "major")
    for t in range(12):
        for prof, mode in ((KK_MAJOR, "major"), (KK_MINOR, "minor")):
            r = np.corrcoef(hist, np.roll(prof, t))[0, 1]
            if r > best[0]:
                best = (r, t, mode)
    return best[1], best[2]


def parse_key(s):
    minor = s.endswith("m")
    name = s[:-1] if minor else s
    alias = {"Db": "C#", "D#": "Eb", "Gb": "F#", "G#": "Ab", "A#": "Bb"}
    return NAMES.index(alias.get(name, name)), ("minor" if minor else "major")


def snap(pitch, scale):
    """小数の音程を、音階に入っているいちばん近い音へ。"""
    cands = [p for p in range(int(pitch) - 2, int(pitch) + 3) if p % 12 in scale]
    return min(cands, key=lambda p: abs(p - pitch))


def quantize(raw, bpm, scale):
    step = 60.0 / bpm / defs.STEPS_PER_BEAT
    t0 = raw[0].start
    out = []
    for n in raw:
        a = int(round((n.start - t0) / step))
        b = max(a + 1, int(round((n.end - t0) / step)))
        p = snap(n.pitch, scale)
        if out and a <= out[-1].start:          # 同じマスに2つ → 後のを捨てる
            continue
        if out and out[-1].end > a:
            out[-1].end = a
        out.append(Note(a, b, p))
    return out, t0


def analyze(path, bpm=None, key=None):
    y, sr = librosa.load(path, sr=defs.SR_IN, mono=True)
    y, _ = librosa.effects.trim(y, top_db=35)
    times, midi = pitch_curve(y, sr)
    midi, tuning = remove_tuning(midi)
    midi = smooth(midi)
    bpm, onset_frames = estimate_tempo(y, sr, bpm)
    rms = librosa.feature.rms(y=y, hop_length=defs.HOP)[0][:len(midi)]
    raw = segment(times, midi, onset_frames, rms)
    if not raw:
        raise SystemExit("音程が取れませんでした。もう少し大きく、はっきり歌ってみてください。")
    tonic, mode = parse_key(key) if key else estimate_key(raw)
    tr = Track(y, times, midi, tuning, raw, bpm, 0.0, tonic, mode, [])
    tr.notes, tr.t0 = quantize(raw, bpm, tr.scale())
    return tr
