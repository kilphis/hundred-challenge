#!/usr/bin/env bash
# 拡張を dist/ に作る。
#   ./build.sh         → dist/chrome/ と dist/firefox/
#   ./build.sh test    → 上に加えて dist/test/(自動確認用。偽ドメイン fake-x.test の権限つき)
# Gleam が吐く ES モジュールの木(build/dev/javascript/)を、そのまま dist/*/js/ に置く。
# 動かなくなったら npx esbuild で1ファイルに束ねる(README 参照)。
set -euo pipefail
cd "$(dirname "$0")"

gleam build --target javascript

targets=(chrome firefox)
[ "${1:-}" = "test" ] && targets+=(test)

for t in "${targets[@]}"; do
  out="dist/$t"
  rm -rf "$out"
  mkdir -p "$out/js" "$out/defs" "$out/themes"
  # "_" で始まる名前は Chrome が拡張の中に置くことを拒む(_gleam_artefacts)。テストと不要物も除く
  rsync -a --exclude 'gleeunit' --exclude '*_test.mjs' --exclude '_gleam_artefacts' \
    --exclude 'gleam@@*' --exclude 'fingerprint' build/dev/javascript/ "$out/js/"
  cp static/gate.html static/gate.css static/gate.js static/background.js "$out/"
  cp static/theme.js static/options.html static/options.css static/options.js "$out/"
  cp static/themes/*.css "$out/themes/"
  cp static/defs/lines.json "$out/defs/"
  cp art/dotp_engine.js art/dotp_defs.js art/dotp_char.js "$out/"
  node build_manifest.mjs "$t" > "$out/manifest.json"
  echo "built $out"
done
