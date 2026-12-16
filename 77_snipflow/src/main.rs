use snipflow::app::App;
use snipflow::cli::{parse_start, USAGE};
use snipflow::{defs, dict, editor, keys};
use gpui::{prelude::*, px, size, Bounds, WindowBounds, WindowOptions};
use gpui_platform::application;
use std::rc::Rc;

fn show(ed: &editor::Editor) -> String {
    let mut s: Vec<char> = ed.st.buf.clone();
    s.insert(ed.st.cur, '|');
    s.into_iter().collect()
}

fn main() {
    // `cargo run src/main.rs --a` のように `src/main.rs` や単独の `--` が付いても読み飛ばす
    let args: Vec<String> = std::env::args().skip(1).filter(|a| !a.ends_with(".rs") && a != "--").collect();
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
