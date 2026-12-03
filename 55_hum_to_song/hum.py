"""鼻歌を曲にする。

  uv run hum.py rec              録音(Enter で止める)→ 曲にする
  uv run hum.py 録音.wav          手元の録音を曲にする
  オプション: --bpm 100  --key Am  --hum(元の鼻歌も重ねる)  --play(できたら再生)
              --style dance(曲調。名前は styles.py の STYLES)
出力は out/ に song.wav, song.mid, roll.png。
"""
import argparse
import datetime
import shutil
import subprocess
from pathlib import Path

import defs
from analyze import NAMES, analyze
from arrange import arrange
from roll import draw
from styles import STYLES
from synth import render, write_midi, write_wav

OUT = Path(__file__).parent / "out"


def record(path):
    if not shutil.which("rec"):
        raise SystemExit("録音には sox が要ります: brew install sox")
    print("● 録音中… 歌い終わったら Enter")
    p = subprocess.Popen(["rec", "-q", "-c", "1", "-r", str(defs.SR_IN), str(path)])
    try:
        input()
    finally:
        p.terminate()
        p.wait()


def next_rec_path():
    """out/rec/日付_順番.wav の、まだ使っていない番号。"""
    d = OUT / "rec"
    d.mkdir(parents=True, exist_ok=True)
    today = datetime.date.today().isoformat()
    n = 1 + max((int(p.stem.rsplit("_", 1)[1]) for p in d.glob(f"{today}_*.wav")
                 if p.stem.rsplit("_", 1)[1].isdigit()), default=0)
    return d / f"{today}_{n}.wav"


def note_name(m):
    return f"{NAMES[m % 12]}{m // 12 - 1}"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src", help="rec か WAV などの音声ファイル")
    ap.add_argument("--bpm", type=float)
    ap.add_argument("--key", help="例: C, F#, Am")
    ap.add_argument("--hum", action="store_true", help="元の鼻歌も重ねる")
    ap.add_argument("--style", choices=STYLES, default="standard", help="曲調")
    ap.add_argument("--play", action="store_true")
    a = ap.parse_args()

    OUT.mkdir(exist_ok=True)
    src = Path(a.src)
    if a.src == "rec":
        src = next_rec_path()
        record(src)
        print(f"録音を保存: {src.relative_to(OUT.parent)}")

    tr = analyze(src, a.bpm, a.key)
    song = arrange(tr, a.style)
    print(f"ずれ {tr.tuning * 100:+.0f} セント / テンポ {tr.bpm:.0f} BPM / 調 {tr.key_name}")
    print("メロディ:", " ".join(note_name(n.pitch) for n in song.melody))
    bar = defs.BEATS_PER_BAR * defs.STEPS_PER_BEAT
    print("コード  :", " | ".join(f"{c.name}({c.roman})" for c in song.chords),
          f"  ({song.steps // bar} 小節)")

    audio = render(song, tr.y if a.hum else None, tr.t0)
    write_wav(OUT / "song.wav", audio)
    write_midi(str(OUT / "song.mid"), song)
    draw(tr, song, OUT / "roll.png")
    print(f"→ {OUT}/song.wav, song.mid, roll.png")
    if a.play:
        subprocess.run(["afplay", str(OUT / "song.wav")])


if __name__ == "__main__":
    main()
