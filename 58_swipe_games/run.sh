#!/bin/zsh
# 各言語をビルドして(変わったものだけ)、ウィンドウを開く。./run.sh --check で全言語の動作確認
cd "${0:a:h}" && mkdir -p bin
b() { [[ $1 -nt $2 ]] || { echo "build $2"; "${@:3}" || echo "  失敗: $2"; } }
b bin/c       lang/slide.c    clang -O2 lang/slide.c -o bin/c
b bin/rust    lang/slide.rs   rustc -O lang/slide.rs -o bin/rust
b bin/go      lang/slide.go   go build -o bin/go lang/slide.go
b bin/zig     lang/slide.zig  zig build-exe lang/slide.zig -lc -O ReleaseSafe -femit-bin=bin/zig
b bin/odin    lang/slide.odin odin build lang/slide.odin -file -out:bin/odin
b bin/nim     lang/slide.nim  nim c -d:release --hints:off -o:bin/nim lang/slide.nim
b bin/cs/slide.dll lang/slide.cs dotnet build lang/slide.cs -o bin/cs -v q
swift build -q && exec .build/debug/Slide "$@"
