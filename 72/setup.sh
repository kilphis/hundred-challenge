#!/bin/sh
# ruby.wasm(Ruby 4.0 版)を vendor/ に取ってくる。初回だけ実行する(wasm は 31MB なので git には入れない)
set -e
cd "$(dirname "$0")"
mkdir -p vendor
tmp=$(mktemp -d)
(cd "$tmp" && npm pack @ruby/4.0-wasm-wasi@2.10.1 >/dev/null && tar xzf ruby-4.0-wasm-wasi-*.tgz)
cp "$tmp/package/dist/ruby+stdlib.wasm" "$tmp/package/dist/browser.umd.js" vendor/
rm -rf "$tmp"
ls -la vendor
