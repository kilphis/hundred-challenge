# /// script
# requires-python = ">=3.10"
# dependencies = ["requests"]
# ///
"""MusicXML を Sinsy の Web サービスに送って wav をもらう。

使い方: uv run sing.py 楽譜.musicxml [-o out.wav] [--voice m00003e_beta]
                          [--alpha -0.3] [--vib 1] [--pitch 0]

声の名前(voice_name)は https://sinsy.sp.nitech.ac.jp/ の画面の設定から取った(2026-12)。
  英語: m00003e_beta(男声, HMM版) / f00002e(女声, HMM版) / f00002e_dnn_beta5(女声, DNN版)
  alpha: 声の質(HMM版は -0.8〜0.8, DNN版は 0.45〜0.65)
  pitch: 半音単位 -24〜24
古い sinsy-cli(2016)は旧 sinsy.jp の画面用で、いまのサイトには合わない。
"""
import argparse
import sys
from pathlib import Path

import requests

BASE = "https://sinsy.sp.nitech.ac.jp"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("score", type=Path)
    ap.add_argument("-o", "--out", type=Path)
    ap.add_argument("--voice", default="m00003e_beta")
    ap.add_argument("--alpha", type=float, default=0.55)
    ap.add_argument("--vib", type=float, default=1.0)
    ap.add_argument("--pitch", type=int, default=0)
    a = ap.parse_args()
    out = a.out or a.score.with_suffix(".wav")

    with a.score.open("rb") as f:
        r = requests.post(
            f"{BASE}/api/synthesize",
            files={"score": (a.score.name, f, "application/xml")},
            params={
                "voice_name": a.voice,
                "alpha": a.alpha,
                "vibpow": a.vib,
                "f0shift": a.pitch,
            },
            timeout=180,
        )
    if r.status_code != 200:
        sys.exit(f"失敗 {r.status_code}: {r.text[:500]}")
    j = r.json()
    wav = (j.get("links") or {}).get("wav") or (j.get("files") or {}).get("resultWav")
    if not wav:
        sys.exit(f"wav の場所がない: {j}")
    if not wav.startswith("http"):
        wav = BASE + wav
    w = requests.get(wav, timeout=180)
    w.raise_for_status()
    out.write_bytes(w.content)
    # j["dur"] には合成ログが丸ごと入っている(長い)ので表示しない
    print(f"ok {out} ({len(w.content)} bytes)")


if __name__ == "__main__":
    main()
