#!/bin/sh
# day55 の聴き比べ画面(ペア A / B)を、この 60_hum_variants/ から開く。day55 のファイルは編集しない。
D55="$(cd "$(dirname "$0")/../55_hum_to_song" && pwd)"
exec uv run --project "$D55" "$D55/gui.py" "$@"
