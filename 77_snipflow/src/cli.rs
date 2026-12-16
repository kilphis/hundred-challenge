//! 起動引数の読み取り。窓を開かずにテストできるよう、main.rs から切り出した。
use crate::app::Start;

pub const USAGE: &str = "snipflow ─ Latex Suite 互換のスニペットで式を打つ(Rust + GPUI)

  cargo run src/main.rs --a    a: ページ埋め(ページは --a 2 のように続ける。1-3)
  cargo run src/main.rs --b    b: 誘爆よけ
  cargo run src/main.rs --c    c: リズム
  cargo run                    メニュー(窓の中で a / b / c)
    同じ意味: cargo run -- a / --ver a / -v a / --mode page|trap|rhythm(`src/main.rs` は付けても付けなくてもよい)
  cargo run -- --sim '台本'    窓なしで打鍵を再生(--trace で1打ずつ)。台本: 文字そのまま / <Tab> <Left> <Right> <Bs> <Undo> <Home> <End> <Sp>
  cargo run -- --check         お題がすべてエンジンで成り立つか確認";

fn pick(name: &str, page: usize) -> Option<Start> {
    Some(match name {
        "a" | "1" | "page" => Start::A(page),
        "b" | "2" | "trap" => Start::B,
        "c" | "3" | "rhythm" => Start::C,
        _ => return None,
    })
}

/// 引数から、最初に開く画面を決める。`src/main.rs`(`.rs` で終わるもの)と単独の `--` は読み飛ばす。
pub fn parse_start(args: &[String]) -> Result<Start, String> {
    let mut name: Option<String> = None;
    let mut page = 0usize;
    let mut it = args.iter();
    while let Some(a) = it.next() {
        match a.as_str() {
            "--" => {}
            s if s.ends_with(".rs") => {}
            "--ver" | "-v" | "--mode" | "-m" => match it.next() {
                Some(v) => name = Some(v.clone()),
                None => return Err(format!("{a} のあとに a / b / c を続けてください")),
            },
            "--page" | "--trap" | "--rhythm" | "--a" | "--b" | "--c" => name = Some(a.trim_start_matches('-').to_string()),
            n if n.parse::<usize>().is_ok() && name.as_deref().is_some_and(|m| pick(m, 0).is_some()) => page = n.parse::<usize>().unwrap().saturating_sub(1),
            n if name.is_none() => name = Some(n.to_string()),
            n => return Err(format!("読めない引数: {n}")),
        }
    }
    match name {
        None => Ok(Start::Menu),
        Some(n) => pick(&n, page).ok_or_else(|| format!("a / b / c のどれかを指定してください(受け取った値: {n})")),
    }
}
