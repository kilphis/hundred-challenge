//! 窓を出さずに画面を撮る(画面外 -10000,-10000 に置いた窓を Metal で描いて、テクスチャを直接読む)。
//! 使い方: cargo run --features shot --bin shot -- <a|b|c|menu> '<打鍵の台本>' <出力.png> [リズムの経過秒] [ページ番号]
use gpui::{px, size, AppContext, KeyDownEvent, Keystroke, Modifiers, VisualTestAppContext};
use snipflow::app::{App, Start};
use snipflow::dict::Dict;
use snipflow::editor::Key;
use snipflow::keys;
use std::rc::Rc;

fn stroke(k: Key) -> Keystroke {
    let (key, ch): (String, Option<String>) = match k {
        Key::Char(' ') => ("space".into(), Some(" ".into())),
        Key::Char(c) => (c.to_lowercase().to_string(), Some(c.to_string())),
        Key::Tab => ("tab".into(), None),
        Key::Back => ("backspace".into(), None),
        Key::Left => ("left".into(), None),
        Key::Right => ("right".into(), None),
        Key::Home => ("home".into(), None),
        Key::End => ("end".into(), None),
        Key::Undo => ("z".into(), None),
    };
    let mut modifiers = Modifiers::default();
    modifiers.platform = k == Key::Undo;
    Keystroke { modifiers, key, key_char: ch }
}

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    let (mode, script, out) = (a[0].clone(), a[1].clone(), a[2].clone());
    let secs: f32 = a.get(3).and_then(|s| s.parse().ok()).unwrap_or(0.0);
    let page: usize = a.get(4).and_then(|s| s.parse::<usize>().ok()).unwrap_or(1).saturating_sub(1);
    let start = match mode.as_str() {
        "a" => Start::A(page),
        "b" => Start::B,
        "c" => Start::C,
        _ => Start::Menu,
    };
    let dict = Rc::new(Dict::load());
    let mut cx = VisualTestAppContext::new(gpui_platform::current_platform(false));
    let handle = cx
        .open_offscreen_window(size(px(1120.), px(840.)), |window, app| app.new(|cx| App::new(dict.clone(), start, window, cx)))
        .unwrap();
    // `<Hint>` は Ctrl+H(解説の表示/非表示)、`<Lab>` は Ctrl+T(試し打ちの出入り)
    let mut rest = script.as_str();
    let mut ctrl: Option<&str> = None;
    loop {
        let cut = ["<Hint>", "<Lab>"].iter().filter_map(|t| rest.find(t).map(|i| (i, *t))).min();
        let (seg, next) = match cut {
            Some((i, t)) => (&rest[..i], Some((t, &rest[i + t.len()..]))),
            None => (rest, None),
        };
        let mut evs: Vec<KeyDownEvent> = Vec::new();
        if let Some(k) = ctrl {
            let mut m = Modifiers::default();
            m.control = true;
            evs.push(KeyDownEvent { keystroke: Keystroke { modifiers: m, key: k.into(), key_char: None }, is_held: false, prefer_character_input: false });
        }
        evs.extend(keys::parse(seg).into_iter().map(|k| KeyDownEvent { keystroke: stroke(k), is_held: false, prefer_character_input: false }));
        for ev in evs {
            handle
                .update(&mut cx, |app, _w, cx| {
                    app.key_event(&ev, cx);
                    cx.notify();
                })
                .unwrap();
        }
        match next {
            Some((t, r)) => {
                ctrl = Some(if t == "<Hint>" { "h" } else { "t" });
                rest = r;
            }
            None => break,
        }
    }
    if secs > 0.0 {
        handle.update(&mut cx, |app, _w, cx| {
            app.debug_advance(secs);
            cx.notify();
        })
        .unwrap();
    }
    cx.run_until_parked();
    let any: gpui::AnyWindowHandle = handle.into();
    let _ = cx.capture_screenshot(any).unwrap(); // 捨て撮り(描画を確定させる)
    cx.run_until_parked();
    let img = cx.capture_screenshot(any).unwrap();
    img.save(&out).unwrap();
    println!("撮影: {out} ({}x{})", img.width(), img.height());
}
