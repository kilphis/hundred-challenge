#!/bin/zsh
# 打鍵の台本を窓なしで流して結果を出す。例: ./sim.sh 'a/b<Tab>' [--trace]
cd "${0:A:h}"
cargo run -q -- --sim "$@" 2>/dev/null
