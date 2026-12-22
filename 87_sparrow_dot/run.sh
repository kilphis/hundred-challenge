#!/bin/zsh
# そのフォルダで ./run.sh (改名されても動くよう自分の場所から相対で動く)
cd "${0:A:h}" && exec uv run game.py "$@"
