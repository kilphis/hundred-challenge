/// 並べる言語。手触りを変えるときは lang/ の中のファイルを書き換える
struct Lang {
    let name: String, feel: String
    let cmd: [String]      // 空なら Swift 自身が動かす
}

let langs: [Lang] = [
    Lang(name: "Swift", feel: "指にぴったり", cmd: []),
    Lang(name: "C", feel: "カチカチ", cmd: ["bin/c"]),
    Lang(name: "Rust", feel: "重い荷物", cmd: ["bin/rust"]),
    Lang(name: "Go", feel: "氷の上。はじいて離す", cmd: ["bin/go"]),
    Lang(name: "Zig", feel: "ひっかかって、ズルッ", cmd: ["bin/zig"]),
    Lang(name: "Odin", feel: "坂道。離すと転がる", cmd: ["bin/odin"]),
    Lang(name: "Nim", feel: "離しても戻らない", cmd: ["bin/nim"]),
    Lang(name: "C#", feel: "磁石。7割で吸い込む", cmd: ["dotnet", "bin/cs/slide.dll"]),
    Lang(name: "JavaScript", feel: "びよーん", cmd: ["node", "lang/slide.js"]),
    Lang(name: "Python", feel: "最初が重い", cmd: ["uv", "run", "--no-project", "lang/slide.py"]),
    Lang(name: "Ruby", feel: "最後が重い", cmd: ["ruby", "lang/slide.rb"]),
    Lang(name: "Lua", feel: "でこぼこ道", cmd: ["lua", "lang/slide.lua"]),
    Lang(name: "Julia", feel: "向かい風。やんだ隙に", cmd: ["julia", "--startup-file=no", "lang/slide.jl"]),
    Lang(name: "Lisp", feel: "残りの半分ずつ", cmd: ["sbcl", "--script", "lang/slide.lisp"]),
    Lang(name: "GDScript", feel: "ためて、離して発射", cmd: ["godot", "--headless", "--path", "lang/godot", "-s", "slide.gd"]),
]
