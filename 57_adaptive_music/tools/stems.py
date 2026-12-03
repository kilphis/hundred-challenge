"""day55 の鼻歌の曲を、パート別のループ音源(audio/*.ogg)に書き出す。

使い方: uv run --project ../55* tools/stems.py [録音名] [曲調]
"""
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

HERE = Path(__file__).resolve().parent.parent
DAY55 = next(p for p in HERE.parent.glob("55*") if (p / "synth.py").exists())
sys.path.insert(0, str(DAY55))

import library  # noqa: E402
from arrange import arrange  # noqa: E402
from synth import KIT, SR, add, echo, voice  # noqa: E402


def main():
    name = sys.argv[1] if len(sys.argv) > 1 else "2026-12-03_3"
    style = sys.argv[2] if len(sys.argv) > 2 else "standard"
    song = arrange(library.listen(DAY55 / "out/rec" / f"{name}.wav"), style)
    st, sty = song.step_sec, song.style
    loop = int(round(song.steps * st * SR))
    parts = {k: np.zeros(loop + 2 * SR) for k in ("melody", "chord", "bass", "drums")}
    for part, notes, tone in (("melody", song.melody, sty.melody_tone),
                              ("chord", song.comp, sty.chord_tone),
                              ("bass", song.bass, sty.bass_tone)):
        for n in notes:
            add(parts[part], n.start * st, voice(n.pitch, (n.end - n.start) * st, tone) * sty.vol[part])
    if sty.echo:
        for part in ("melody", "chord"):
            parts[part] = echo(parts[part], sty.echo[0] * st, sty.echo[1])
    drum = {k: KIT[k]() * sty.vol[k] for k in sty.drums}
    for s, k in song.drums:
        add(parts["drums"], s * st, drum[k])
    for k, y in parts.items():       # 最後の音の余韻は、ループの頭に重ねる
        y[:len(y) - loop] += y[loop:]
        parts[k] = y[:loop]
    gain = 0.9 / np.max(np.abs(sum(parts.values())))   # 全パート同時でも割れない大きさ
    for k, y in parts.items():
        with sf.SoundFile(HERE / "audio" / f"{k}.ogg", "w", SR, 1, format="OGG", subtype="VORBIS") as f:
            for i in range(0, loop, SR):
                f.write((y[i:i + SR] * gain).astype(np.float32))
    print(f"{name} / {sty.label}: {song.bpm:.1f} BPM, {loop / SR:.1f} 秒 x {len(parts)} パート")


main()
