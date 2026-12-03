"""録音1本ごとに曲を作って out/songs/ に置く(GUI 用の置き場)。

out/rec/<名前>.wav  →  out/songs/<名前>.wav(曲) / .json(テンポ・調・コード) / .png(ロール)
標準以外の曲調は <名前>_<曲調>.wav のように分ける。
"""
import json
import threading
from functools import lru_cache
from pathlib import Path

import librosa
import numpy as np

import defs
from analyze import NAMES, analyze
from arrange import arrange
from roll import draw
from synth import SR, render, write_wav

OUT = Path(__file__).parent / "out"
REC = OUT / "rec"
SONGS = OUT / "songs"
DEFS = [Path(__file__).parent / f for f in ("defs.py", "styles.py")]
lock = threading.Lock()            # 曲づくりは1つずつ


def recordings():
    return sorted(REC.glob("*.wav"))


def song_path(rec, style="standard"):
    tail = "" if style == "standard" else f"_{style}"
    return SONGS / f"{Path(rec).stem}{tail}.wav"


def info_path(rec, style="standard"):
    return song_path(rec, style).with_suffix(".json")


def has_song(rec, style="standard"):
    """作った曲があり、そのあと型や数値を書き換えていないか。"""
    p = info_path(rec, style)
    return song_path(rec, style).exists() and p.exists() and \
        p.stat().st_mtime > max(f.stat().st_mtime for f in DEFS)


@lru_cache(maxsize=16)
def listen(rec):
    """聞き取りは曲調によらないので、録音ごとに1回だけ。"""
    return analyze(rec)


def note_name(m):
    return f"{NAMES[m % 12]}{m // 12 - 1}"


def build(rec, style="standard"):
    """録音から曲を作って保存し、情報の dict を返す。"""
    with lock:
        return _build(rec, style)


def _build(rec, style):
    SONGS.mkdir(parents=True, exist_ok=True)
    tr = listen(rec)
    song = arrange(tr, style)
    write_wav(song_path(rec, style), render(song))
    draw(tr, song, song_path(rec, style).with_suffix(".png"))
    bar = defs.BEATS_PER_BAR * defs.STEPS_PER_BEAT
    info = {
        "bpm": round(tr.bpm, 1),
        "key": tr.key_name,
        "tuning_cent": round(tr.tuning * 100),
        "t0": tr.t0,               # 曲の 0 秒 = 録音の t0 秒
        "bars": song.steps // bar,
        "chords": [c.name for c in song.chords],
        "melody": [note_name(n.pitch) for n in song.melody],
    }
    info_path(rec, style).write_text(json.dumps(info, ensure_ascii=False, indent=1))
    return info


def load_info(rec, style="standard"):
    return json.loads(info_path(rec, style).read_text())


def load_audio(path):
    """再生用に SR(曲と同じ)のモノラルで読み、ピークを 0.9 に揃える。"""
    y, _ = librosa.load(path, sr=SR, mono=True)
    return (y / (np.max(np.abs(y)) + 1e-9) * 0.9).astype(np.float32)
