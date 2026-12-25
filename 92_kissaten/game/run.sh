#!/bin/zsh
# そのフォルダで ./run.sh  (--bot でボットが遊ぶ。窓なしで絵を撮る: ./cafe --shot a.png --at 20 --bot)
cd "${0:A:h}" && odin build . -out:cafe && exec ./cafe "$@"
