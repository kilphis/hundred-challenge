#!/bin/sh
# 使い方: ./run.sh        (無いものだけ作って Rerun を開く)
#         ./run.sh --redo (区間を変えたときなど、骨格の推定からやり直す)
cd "$(dirname "$0")" || exit 1
unset VIRTUAL_ENV
[ -f video/src.mp4 ] || { mkdir -p video && uvx yt-dlp -f "bv*[height<=720][vcodec^=avc1]" -o "video/src.%(ext)s" "$(uv run python -c 'from defs import URL; print(URL)')"; } || exit 1
[ "$1" = "--redo" ] && rm -f out/pose.npz
[ -f out/pose.npz ] || uv run pose.py || exit 1
uv run show.py || exit 1
[ "$1" = "--no-open" ] || uv run rerun out/mocap.rrd
