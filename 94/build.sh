#!/bin/zsh
# 公開するファイルだけを dist/ に集める(ここに書いた物しか公開されない。.env やスクリプトは入らない)
set -e
cd "${0:A:h}"
rm -rf dist
mkdir dist
cp index.html explain.html style.css game.js data.js dist/
cp -R models dist/
echo "dist/: $(find dist -type f | wc -l | tr -d ' ') ファイル, $(du -sh dist | cut -f1)"
