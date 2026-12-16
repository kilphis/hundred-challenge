//! 3つの遊び方で共通の部品。
use crate::editor::Editor;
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
        }
    }
    row = flush(row, &mut run, run_kind);
    row.into_any_element()
}

pub fn help(text: &str) -> AnyElement {
    div().text_size(px(12.0)).text_color(c(DIM)).child(text.to_string()).into_any_element()
}
