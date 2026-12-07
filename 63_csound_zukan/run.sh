#!/bin/sh
# defs.py の割り当てで3人に分け(split.py → ensemble.mid)、Csound の楽器で鳴らして wav に書き出し、再生する
# 使い方: ./run.sh [出力wav]   (省略時は out.wav)
cd "$(dirname "$0")"
wav="${1:-out.wav}"
uv run split.py && csound piano.csd -F ensemble.mid -o "$wav" && afplay "$wav"
