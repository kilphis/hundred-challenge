#!/bin/sh
# web/ を配信する → http://localhost:8061
cd "$(dirname "$0")/web" && exec uv run --no-project python -m http.server ${PORT:-8061}
