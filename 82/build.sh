#!/bin/zsh
# Rust → WASM をビルドして web/quiz.wasm に置く。テストも走らせる。
cd "${0:A:h}/wasm" || exit 1
cargo test --quiet || exit 1
cargo build --release --target wasm32-unknown-unknown || exit 1
cp target/wasm32-unknown-unknown/release/shadow_quiz.wasm ../web/quiz.wasm
ls -l ../web/quiz.wasm
