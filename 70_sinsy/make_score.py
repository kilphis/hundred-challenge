# /// script
# requires-python = ">=3.10"
# dependencies = []
# ///
"""テキストの楽譜(songs/*.txt)を MusicXML にする。書式は score.py の先頭を参照。

使い方: uv run make_score.py songs/twinkle.txt out/twinkle.musicxml [--bpm 90]
"""
import argparse
from pathlib import Path

from score import to_musicxml

ap = argparse.ArgumentParser()
ap.add_argument("song", type=Path)
ap.add_argument("out", type=Path)
ap.add_argument("--bpm", type=int, default=90)
a = ap.parse_args()
a.out.write_text(to_musicxml(a.song.read_text(encoding="utf-8"), a.bpm), encoding="utf-8")
print("wrote", a.out)
