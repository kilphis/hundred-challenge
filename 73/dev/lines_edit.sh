#!/usr/bin/env bash
# セリフ編集ページ(static/defs/lines.json を一覧・編集・保存)。http://127.0.0.1:8074/
cd "$(dirname "$0")"
exec uv run --no-project lines_edit.py --open "$@"
