---
tags: [100日チャレンジ]
---


```つぶやき 2026-12-16 11:29 session:2b416b38
76で今進めている打鍵ゴルフ、gpui版を作ろうって話をしてたと思うけど、それは77で進めようか
となるとrustで書き直す必要があるかな
ならもうアイデアをゴルフからガッツリ変えて
```


```つぶやき 2026-12-16 11:32 session:2b416b38
やや、あなたは何か勘違いをしている
数式をタイプするのは同じだけど、ゴルフという体験だけを変えてほしい
```


```つぶやき 2026-12-16 11:43 session:17c096e4
buildした中間生成物がvalutの外に出ているか確認して
```


```つぶやき 2026-12-16 11:44 session:2b416b38
cargo run src/main.rs
の時フラグをつけてver. a,b,cを起動できるようにしてほしい
もう聞かなくていいから全部作って
```


```つぶやき 2026-12-16 12:11 session:2b416b38



    Finished `dev` profile [unoptimized + debuginfo] target(s) in 24.27s
(lab) 77 % ls
Cargo.lock              okimochi.md             src
Cargo.toml              prompt.md               target
CLAUDE.md               proposals.md
idea.md                 rust-toolchain.toml
(lab) 77 % cargo run src/main.rs
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.37s
     Running `target/debug/snipflow src/main.rs`
^C
(lab) 77 % cargo run src/main.rs
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.49s
     Running `target/debug/snipflow src/main.rs`
a / b / c のどれかを指定してください(受け取った値: src/main.rs)

snipflow ─ Latex Suite 互換のスニペットで式を打つ(Rust + GPUI)

  cargo run -- a [ページ 1-3]   a: ページ埋め
  cargo run -- b                b: 誘爆よけ
  cargo run -- c                c: リズム
  cargo run                     メニュー(窓の中で a / b / c)
    別名: --ver a / -v a / --mode page|trap|rhythm
  cargo run -- --sim '台本'     窓なしで打鍵を再生(--trace で1打ずつ)。台本: 文字そのまま / <Tab> <Left> <Right> <Bs> <Undo> <Home> <End> <Sp>
  cargo run -- --check          お題がすべてエンジンで成り立つか確認
(lab) 77 % cargo run src/main.rs --a
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.47s
     Running `target/debug/snipflow src/main.rs --a`
読めない引数: --a

snipflow ─ Latex Suite 互換のスニペットで式を打つ(Rust + GPUI)

  cargo run -- a [ページ 1-3]   a: ページ埋め
  cargo run -- b                b: 誘爆よけ
  cargo run -- c                c: リズム
  cargo run                     メニュー(窓の中で a / b / c)
    別名: --ver a / -v a / --mode page|trap|rhythm
  cargo run -- --sim '台本'     窓なしで打鍵を再生(--trace で1打ずつ)。台本: 文字そのまま / <Tab> <Left> <Right> <Bs> <Undo> <Home> <End> <Sp>
  cargo run -- --check          お題がすべてエンジンで成り立つか確認
(lab) 77 % cargo run src/main.rs --c
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.44s
     Running `target/debug/snipflow src/main.rs --c`
読めない引数: --c

snipflow ─ Latex Suite 互換のスニペットで式を打つ(Rust + GPUI)

  cargo run -- a [ページ 1-3]   a: ページ埋め
  cargo run -- b                b: 誘爆よけ
  cargo run -- c                c: リズム
  cargo run                     メニュー(窓の中で a / b / c)
    別名: --ver a / -v a / --mode page|trap|rhythm
  cargo run -- --sim '台本'     窓なしで打鍵を再生(--trace で1打ずつ)。台本: 文字そのまま / <Tab> <Left> <Right> <Bs> <Undo> <Home> <End> <Sp>
  cargo run -- --check          お題がすべてエンジンで成り立つか確認
(lab) 77 % cargo run src/main.rs -- c
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.39s
     Running `target/debug/snipflow src/main.rs -- c`
読めない引数: --

snipflow ─ Latex Suite 互換のスニペットで式を打つ(Rust + GPUI)

  cargo run -- a [ページ 1-3]   a: ページ埋め
  cargo run -- b                b: 誘爆よけ
  cargo run -- c                c: リズム
  cargo run                     メニュー(窓の中で a / b / c)
    別名: --ver a / -v a / --mode page|trap|rhythm
  cargo run -- --sim '台本'     窓なしで打鍵を再生(--trace で1打ずつ)。台本: 文字そのまま / <Tab> <Left> <Right> <Bs> <Undo> <Home> <End> <Sp>
  cargo run -- --check          お題がすべてエンジンで成り立つか確認
```


```つぶやき 2026-12-16 12:34 session:2b416b38
正解がわかんないのでお手本を示して欲しいんだ
```


```つぶやき 2026-12-16 13:14 session:17c096e4
深さ4の探索をしたって言ってるけど、treeを使えばいいのに
```


```つぶやき 2026-12-16 13:15 session:17c096e4
深さ4の探索をしたって言ってるけど、treeを使えばいいのに
そっちの方がトークンも楽でしょ
```


```つぶやき 2026-12-16 13:49 session:f1f8fd97
日付は変わったがどんな感じだい
```


```つぶやき 2026-12-16 13:49 session:2b416b38
クイズではなくタイピングゲームだと定義し直して
```


```つぶやき 2026-12-16 17:17 session:287a6853
タブはTABって表記しようか
```


```つぶやき 2026-12-16 17:21 session:ea0e4d08
誘爆避け、みたいな問題はあっていいと思う。
ただ、andの問題で
andって打ったらどうなるのかを試してみたい人がそのさきを見れるようにしたいよね
せっかくGPUIを使ってるんだから長い数式を打つのを楽しめるようにしたい
77のタイピングアプリはそういうサブテーマで作っていこう
```
