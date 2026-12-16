//! 3つの遊び方で共通の部品。
use crate::editor::Editor;
use crate::guide::{cap, is_move, Guide, Score};
use crate::hint::Step;
use crate::style::*;
use crate::texview;
use gpui::{div, prelude::*, px, AnyElement, SharedString};

pub fn pill(label: &str, value: String, color: u32) -> AnyElement {
    div()
        .flex()
        .flex_row()
        .items_baseline()
        .gap(px(6.0))
        .px(px(12.0))
        .py(px(6.0))
        .rounded(px(8.0))
        .bg(c(PANEL2))
        .child(div().text_size(px(12.0)).text_color(c(DIM)).child(label.to_string()))
        .child(div().text_size(px(22.0)).font_family(MONO).text_color(c(color)).child(value))
        .into_any_element()
}

pub fn small(text: impl Into<SharedString>, color: u32) -> AnyElement {
    div().text_size(px(13.0)).text_color(c(color)).child(text.into()).into_any_element()
}

pub fn fmt_time(secs: f32) -> String {
    format!("{:02}:{:04.1}", (secs / 60.0) as u32, secs % 60.0)
}

/// 紙の地に式を組んだカード
pub fn paper(size: f32, src: &str, min_h: f32) -> AnyElement {
    div()
        .flex()
        .items_center()
        .min_h(px(min_h))
        .px(px(22.0))
        .py(px(10.0))
        .rounded(px(10.0))
        .bg(c(PAPER))
        .text_color(c(PAPER_INK))
        .child(texview::math(src, size, &paper_ink()))
        .into_any_element()
}

/// 打っているソースを、カーソルと「次に打つ穴」つきで見せる。
pub fn source_line(ed: &Editor, size: f32) -> AnyElement {
    let st = &ed.st;
    let n = st.buf.len();
    let mut hot = vec![0u8; n + 1]; // 1=いま打つ穴(既定テキスト) 2=次以降の穴
    let mut marks = vec![0u8; n + 1];
    for (kind, s) in st.active.iter().map(|s| (1u8, s)).chain(st.pending.iter().map(|s| (2u8, s))) {
        for &(a, b) in &s.ranges {
            if a == b {
                marks[a.min(n)] = kind;
            }
            for h in hot.iter_mut().take(b.min(n)).skip(a) {
                *h = (*h).max(kind);
            }
        }
    }
    let mut row = div().flex().flex_row().flex_wrap().items_center().font_family(MONO).text_size(px(size));
    let caret = || div().w(px(2.0)).h(px(size * 1.25)).bg(c(ACCENT)).into_any_element();
    let marker = |k: u8| div().w(px(size * 0.4)).h(px(size * 1.0)).mx(px(1.0)).rounded(px(2.0)).bg(c(if k == 1 { WARN } else { 0x4a4f78 })).into_any_element();
    let mut run = String::new();
    let mut run_kind = 0u8;
    let flush = |row: gpui::Div, run: &mut String, kind: u8| -> gpui::Div {
        if run.is_empty() {
            return row;
        }
        let col = match kind {
            1 => WARN,
            2 => ACCENT,
            _ => FG,
        };
        let mut d = div().text_color(c(col)).whitespace_nowrap().child(std::mem::take(run).replace(' ', "\u{00a0}"));
        if kind == 1 {
            d = d.bg(c(0x3a3320));
        }
        row.child(d)
    };
    for i in 0..=n {
        if i == st.cur || marks[i] != 0 {
            row = flush(row, &mut run, run_kind);
            if marks[i] != 0 && st.cur != i {
                row = row.child(marker(marks[i]));
            }
            if i == st.cur {
                row = row.child(caret());
            }
        }
        if i < n {
            if hot[i] != run_kind {
                row = flush(row, &mut run, run_kind);
                run_kind = hot[i];
            }
            run.push(st.buf[i]);
            if st.buf[i] == ' ' {
                row = flush(row, &mut run, run_kind); // 単語ごとに切って、長い式は折り返せるように
            }
        }
    }
    row = flush(row, &mut run, run_kind);
    row.into_any_element()
}

pub fn help(text: &str) -> AnyElement {
    div().text_size(px(12.0)).text_color(c(DIM)).child(text.to_string()).into_any_element()
}

/// 式の長さに合わせた組版の大きさ(長い式は小さく)
pub fn fit_size(src: &str) -> f32 {
    match src.trim().chars().count() {
        0..=22 => 36.0,
        23..=36 => 30.0,
        _ => 24.0,
    }
}

/// 打つキー列(キーキャップ)。打ち終えた分は緑、いま打つキーは青、打ち間違えた直後はそのキーが赤。
/// カーソルや取り消しのキー(←→ ⌘Z など)は黄色で、文字のキーと見分けられる。
pub fn key_line(g: &Guide, size: f32) -> AnyElement {
    let flash = g.wrong;
    let mut row = div().flex().flex_row().flex_wrap().gap(px(5.0));
    for (i, &k) in g.keys.iter().enumerate() {
        let (bg, fg, edge) = if i < g.pos {
            (0x1d3326, OK, 0x1d3326)
        } else if i == g.pos {
            if flash.is_some() {
                (0x4a1f2a, BAD, BAD)
            } else {
                (ACCENT, BG, ACCENT)
            }
        } else {
            (PANEL2, if is_move(k) { WARN } else { FG }, 0x34344c)
        };
        row = row.child(
            div()
                .min_w(px(size * 1.2))
                .h(px(size * 1.35))
                .px(px(6.0))
                .flex()
                .items_center()
                .justify_center()
                .rounded(px(6.0))
                .border_1()
                .border_color(c(edge))
                .bg(c(bg))
                .font_family(MONO)
                .text_size(px(size))
                .text_color(c(fg))
                .child(cap(k)),
        );
    }
    row.into_any_element()
}

/// 速さ・正確さ・コンボ(見出しの右に並べる)
pub fn perf(score: &Score, secs: f32) -> Vec<AnyElement> {
    let acc = score.accuracy();
    vec![
        pill("打鍵/分", format!("{:.0}", score.kpm(secs)), FG),
        pill("正確さ", format!("{acc:.0}%"), if acc >= 98.0 { OK } else if acc >= 90.0 { WARN } else { BAD }),
        pill("コンボ", score.combo.to_string(), if score.combo >= 10 { OK } else { FG }),
    ]
}

/// 解説パネル: 「打つキー → 何が出るか」を1行ずつ。いま打っているキーの行が光る。
/// active = いま打つキーの番号(打ち終えたら None)。extra は先頭に足す説明。
pub fn hint_panel(title: String, extra: Vec<AnyElement>, steps: &[Step], active: Option<usize>) -> AnyElement {
    let mut col = div()
        .flex()
        .flex_col()
        .gap(px(3.0))
        .p(px(12.0))
        .rounded(px(10.0))
        .bg(c(PANEL))
        .child(div().text_size(px(14.0)).text_color(c(WARN)).pb(px(4.0)).child(title));
    for e in extra {
        col = col.child(e);
    }
    let mut from = 0usize;
    for s in steps {
        let now = active.is_some_and(|a| a >= from && a < from + s.n);
        let past = active.is_none_or(|a| a >= from + s.n);
        from += s.n;
        let mut info = div().flex().flex_col().flex_1();
        if !s.out.is_empty() {
            info = info.child(div().font_family(MONO).text_size(px(13.0)).text_color(c(OK)).child(format!("⇒ {}", s.out)));
        }
        info = info.child(div().text_size(px(12.0)).text_color(c(DIM)).child(s.label.clone()));
        let keys_col = if now { ACCENT } else if past { 0x5a6a60 } else { DIM };
        let mut cell = div()
            .flex()
            .flex_row()
            .items_start()
            .gap(px(10.0))
            .px(px(4.0))
            .py(px(1.0))
            .rounded(px(6.0))
            .child(div().w(px(150.0)).flex_none().px(px(8.0)).py(px(2.0)).rounded(px(6.0)).bg(c(PANEL2)).font_family(MONO).text_size(px(14.0)).text_color(c(keys_col)).child(s.keys.clone()))
            .child(info);
        if now {
            cell = cell.bg(c(0x23304f));
        } else if past {
            cell = cell.opacity(0.55);
        }
        col = col.child(cell);
    }
    col.into_any_element()
}
