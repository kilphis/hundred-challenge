//! a: ページ埋め(写経・板書スピード)。式の列を上から順に打って、1ページを完成させる。
use crate::defs::{make_items, Item, PAGES};
use crate::dict::Dict;
use crate::editor::norm;
use crate::style::*;
use crate::typer::{map_key, Typer};
use crate::ui::*;
use gpui::{div, prelude::*, px, AnyElement, KeyDownEvent};
use std::{rc::Rc, time::Instant};

pub enum Flow {
    Stay,
    Menu,
}

struct Done {
    target: String,
    keys: u32,
    undos: u32,
    model: &'static str,
    model_keys: usize,
    skipped: bool,
}

pub struct PageGame {
    dict: Rc<Dict>,
    page: usize,
    items: Vec<Item>,
    line: usize,
    typer: Typer,
    done: Vec<Done>,
    t0: Option<Instant>,
    t_end: Option<f32>,
}

impl PageGame {
    pub fn new(dict: &Rc<Dict>, page: usize) -> PageGame {
        let page = page % PAGES.len();
        PageGame {
            dict: dict.clone(),
            page,
            items: make_items(dict, PAGES[page].lines),
            line: 0,
            typer: Typer::new(dict),
            done: Vec::new(),
            t0: None,
            t_end: None,
        }
    }
    fn finished(&self) -> bool {
        self.line >= self.items.len()
    }
    fn secs(&self) -> f32 {
        self.t_end.or(self.t0.map(|t| t.elapsed().as_secs_f32())).unwrap_or(0.0)
    }
    fn finish_line(&mut self, skipped: bool) {
        let it = &self.items[self.line];
        self.done.push(Done { target: it.target.clone(), keys: self.typer.keys, undos: self.typer.undos, model: it.model, model_keys: it.model_keys, skipped });
        self.line += 1;
        self.typer.reset();
        if self.finished() {
            self.t_end = self.t0.map(|t| t.elapsed().as_secs_f32());
        }
    }

    pub fn key(&mut self, ev: &KeyDownEvent) -> Flow {
        let ks = &ev.keystroke;
        match ks.key.as_str() {
            "escape" => return Flow::Menu,
            "enter" => {
                if self.finished() {
                    let (d, p) = (self.dict.clone(), self.page + 1);
                    *self = PageGame::new(&d, p);
                } else if self.t0.is_some() {
                    self.finish_line(true);
                }
                return Flow::Stay;
            }
            "r" if self.finished() => {
                let (d, p) = (self.dict.clone(), self.page);
                *self = PageGame::new(&d, p);
                return Flow::Stay;
            }
            _ => {}
        }
        if self.finished() {
            return Flow::Stay;
        }
        if let Some(k) = map_key(ks) {
            self.t0.get_or_insert_with(Instant::now);
            self.typer.press(k, None);
            if norm(&self.typer.ed.text()) == norm(&self.items[self.line].target) {
                self.finish_line(false);
            }
        }
        Flow::Stay
    }

    pub fn view(&self) -> AnyElement {
        let total_keys: u32 = self.done.iter().map(|d| d.keys).sum::<u32>() + self.typer.keys;
        let head = div()
            .flex()
            .flex_row()
            .items_center()
            .gap(px(10.0))
            .child(div().text_size(px(20.0)).text_color(c(ACCENT)).child(format!("a  ページ埋め ─ {} ({}/{})", PAGES[self.page].title, self.page + 1, PAGES.len())))
            .child(div().flex_1())
            .child(pill("行", format!("{}/{}", self.line.min(self.items.len()), self.items.len()), FG))
            .child(pill("時間", fmt_time(self.secs()), FG))
            .child(pill("打鍵", total_keys.to_string(), FG));
        let body = if self.finished() { self.result() } else { self.play() };
        div().flex().flex_col().gap(px(14.0)).size_full().p(px(22.0)).child(head).child(body).into_any_element()
    }

    fn play(&self) -> AnyElement {
        let it = &self.items[self.line];
        let skip = self.done.len().saturating_sub(3);
        let mut col = div().flex().flex_col().gap(px(8.0));
        for d in &self.done[skip..] {
            let meta = if d.skipped { "あきらめ".to_string() } else { format!("{}打", d.keys) };
            col = col.child(
                div().flex().flex_row().items_center().gap(px(12.0)).child(div().flex_1().child(paper(26.0, &d.target, 46.0))).child(
                    div().w(px(90.0)).text_size(px(13.0)).text_color(c(if d.skipped { BAD } else { OK })).child(meta),
                ),
            );
        }
        col.child(small("お題", DIM))
            .child(paper(38.0, &it.target, 96.0))
            .child(div().font_family(MONO).text_size(px(15.0)).text_color(c(DIM)).child(it.target.trim().to_string()))
            .child(small("あなた", DIM))
            .child(div().px(px(14.0)).py(px(12.0)).rounded(px(8.0)).bg(c(PANEL)).min_h(px(54.0)).child(source_line(&self.typer.ed, 24.0)))
            .child(paper(38.0, &self.typer.ed.text(), 96.0))
            .child(help("Tab=展開・次の穴   ⌘Z=やり直し   Enter=この行をあきらめる   Esc=メニュー   (空白の違いは見ません)"))
            .into_any_element()
    }

    fn result(&self) -> AnyElement {
        let mine: u32 = self.done.iter().map(|d| d.keys).sum();
        let model: usize = self.done.iter().map(|d| d.model_keys).sum();
        let mut col = div().flex().flex_col().gap(px(6.0)).child(
            div().text_size(px(24.0)).text_color(c(OK)).child(format!("ページ完成  {}  打鍵 {mine}(お手本 {model})", fmt_time(self.secs()))),
        );
        for d in &self.done {
            col = col.child(
                div().flex().flex_row().items_center().gap(px(12.0)).child(div().w(px(430.0)).child(paper(22.0, &d.target, 40.0))).child(
                    div()
                        .flex()
                        .flex_col()
                        .child(small(
                            format!("あなた {}打{}{}   お手本 {}打", d.keys, if d.undos > 0 { format!("(やり直し{})", d.undos) } else { String::new() }, if d.skipped { "  あきらめ" } else { "" }, d.model_keys),
                            if d.skipped { BAD } else { FG },
                        ))
                        .child(div().font_family(MONO).text_size(px(12.0)).text_color(c(DIM)).child(d.model.to_string())),
                ),
            );
        }
        col.child(help("Enter=次のページ   R=もう一度   Esc=メニュー   ※お手本は1つの例です。もっと短い打ち方もあります"))
            .into_any_element()
    }
}
