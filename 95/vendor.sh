#!/bin/zsh
# PlayCanvas 本体を配信フォルダに置く(git には入れない)
cd "${0:A:h}"
mkdir -p public/vendor && cp node_modules/playcanvas/build/playcanvas.min.mjs public/vendor/playcanvas.mjs
