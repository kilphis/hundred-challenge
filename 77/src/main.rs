use snipflow::app::{App, Start};
use snipflow::{defs, dict, editor, keys};
use gpui::{prelude::*, px, size, Bounds, WindowBounds, WindowOptions};
use gpui_platform::application;
use std::rc::Rc;

const USAGE: &str = "snipflow ─ Latex Suite 互換のスニペットで式を打つ(Rust + GPUI)

  cargo run -- a [ページ 1-3]   a: ページ埋め
  cargo run -- b                b: 誘爆よけ
  cargo run -- c                c: リズム
  cargo run                     メニュー(窓の中で a / b / c)
    別名: --ver a / -v a / --mode page|trap|rhythm
  cargo run -- --sim '台本'     窓なしで打鍵を再生(--trace で1打ずつ)。台本: 文字そのまま / <Tab> <Left> <Right> <Bs> <Undo> <Home> <End> <Sp>
  cargo run -- --check          お題がすべてエンジンで成り立つか確認";

fn show(ed: &editor::Editor) -> String {
    let mut s: Vec<char> = ed.st.buf.clone();
    s.insert(ed.st.cur, '|');
    s.into_iter().collect()
}

fn pick(name: &str, page: usize) -> Option<Start> {
    Some(match name {
        "a" | "1" | "page" => Start::A(page),
        "b" | "2" | "trap" => Start::B,
        "c" | "3" | "rhythm" => Start::C,
        _ => return None,
    })
}

fn parse_start(args: &[String]) -> Result<Start, String> {
    let mut name: Option<String> = None;
    let mut page = 0usize;
    let mut it = args.iter();
    while let Some(a) = it.next() {
        match a.as_str() {
            "--ver" | "-v" | "--mode" | "-m" => name = it.next().cloned(),
            "--page" | "--trap" | "--rhythm" => name = Some(a.trim_start_matches('-').to_string()),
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

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let dict = Rc::new(dict::Dict::load());
    match args.first().map(|s| s.as_str()) {
        Some("--help") | Some("-h") => return println!("{USAGE}"),
        Some("--check") => {
            let bad = defs::check(&dict);
            println!("問題 {bad} 件");
            std::process::exit(if bad == 0 { 0 } else { 1 });
        }
        Some("--sim") => {
            let script = args.get(1).cloned().unwrap_or_default();
            let trace = args.iter().any(|a| a == "--trace");
            let mut ed = editor::Editor::new(dict.clone());
            for (n, k) in keys::parse(&script).into_iter().enumerate() {
                let evs = ed.press(k);
                if trace {
                    println!("{n:>3} {k:?} -> {}   {evs:?}", show(&ed));
                }
            }
            println!("{}", ed.text());
            println!("カーソル付き: {}", show(&ed));
            println!("辞書 {} 件(読めずに落とした {} 件)", dict.len(), dict.dropped.len());
            return;
        }
        _ => {}
    }
    let start = match parse_start(&args) {
        Ok(s) => s,
        Err(e) => {
            eprintln!("{e}\n\n{USAGE}");
            std::process::exit(2);
        }
    };
    application().run(move |cx: &mut gpui::App| {
        let bounds = Bounds::centered(None, size(px(1120.), px(840.)), cx);
        cx.open_window(
            WindowOptions { window_bounds: Some(WindowBounds::Windowed(bounds)), ..Default::default() },
            move |window, cx| cx.new(|cx| App::new(dict.clone(), start, window, cx)),
        )
        .detach_and_log_err(cx);
        cx.activate(true);
    });
}
