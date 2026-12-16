//! a: ページ埋め(写経・板書スピード)。画面の「打つキー」を1打ずつ打って、式の列を上から順に組み上げ、1ページを完成させる。
use crate::defs::{make_items, Item, PAGES};
use crate::dict::Dict;
use crate::guide::{cap, rank, Guide, Hit, Score};
use crate::keys;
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
    model: &'static str,
    keys: u32,
    miss: u32,
    skipped: bool,
}

pub struct PageGame {
    dict: Rc<Dict>,
    page: usize,
    items: Vec<Item>,
    line: usize,
    typer: Typer,
    guide: Guide,
    score: Score,
    line_miss: u32,
    done: Vec<Done>,
    t0: Option<Instant>,
    t_end: Option<f32>,
    hint: bool,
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
            guide: Guide::new(PAGES[page].lines[0]),
            score: Score::default(),
            line_miss: 0,
            done: Vec::new(),
            t0: None,
            t_end: None,
            hint: true,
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
        self.done.push(Done { target: it.target.clone(), model: it.model, keys: self.typer.keys, miss: self.line_miss, skipped });
        if skipped {
            self.score.combo = 0;
        }
        self.line += 1;
        self.line_miss = 0;
        self.typer.reset();
        if self.finished() {
            self.t_end = self.t0.map(|t| t.elapsed().as_secs_f32());
        } else {
            self.guide = Guide::new(self.items[self.line].model);
        }
    }

    pub fn key(&mut self, ev: &KeyDownEvent) -> Flow {
        let ks = &ev.keystroke;
        if ks.modifiers.control && ks.key == "h" {
            self.hint = !self.hint; // 解説の表示・非表示
            return Flow::Stay;
        }
        match ks.key.as_str() {
            "escape" => return Flow::Menu,
            "enter" => {
                if self.finished() {
                    let (d, p, h) = (self.dict.clone(), self.page + 1, self.hint);
                    *self = PageGame::new(&d, p);
                    self.hint = h;
                } else if self.t0.is_some() {
                    self.finish_line(true);
                }
                return Flow::Stay;
            }
            "r" if self.finished() => {
                let (d, p, h) = (self.dict.clone(), self.page, self.hint);
                *self = PageGame::new(&d, p);
                self.hint = h;
                return Flow::Stay;
            }
            _ => {}
        }
        if self.finished() {
            return Flow::Stay;
        }
        if let Some(k) = map_key(ks) {
            self.t0.get_or_insert_with(Instant::now);
            match self.guide.press(k) {
                Hit::Miss => {
                    self.score.miss();
                    self.line_miss += 1;
                }
                h => {
                    self.score.hit();
                    self.typer.press(k, None);
                    if h == Hit::Done {
                        self.finish_line(false);
                    }
                }
            }
        }
        Flow::Stay
    }

    pub fn view(&self) -> AnyElement {
        let mut head = div()
            .flex()
            .flex_row()
            .items_center()
            .gap(px(10.0))
            .child(div().text_size(px(20.0)).text_color(c(ACCENT)).child(format!("a  ページ埋め ─ {} ({}/{})", PAGES[self.page].title, self.page + 1, PAGES.len())))
            .child(div().flex_1())
            .child(pill("行", format!("{}/{}", self.line.min(self.items.len()), self.items.len()), FG))
            .child(pill("時間", fmt_time(self.secs()), FG));
        for p in perf(&self.score, self.secs()) {
            head = head.child(p);
        }
        let body = if self.finished() { self.result() } else { self.play() };
        div().flex().flex_col().gap(px(14.0)).size_full().p(px(22.0)).child(head).child(body).into_any_element()
    }

    fn play(&self) -> AnyElement {
        let it = &self.items[self.line];
        let sz = fit_size(&it.target);
        let keep = if self.hint { 1 } else { 3 };
        let skip = self.done.len().saturating_sub(keep);
        let mut done = div().flex().flex_col().gap(px(8.0));
        for d in &self.done[skip..] {
            let meta = if d.skipped { "とばした".to_string() } else if d.miss == 0 { format!("{}打 ノーミス", d.keys) } else { format!("{}打 ミス{}", d.keys, d.miss) };
            done = done.child(
                div().flex().flex_row().items_center().gap(px(12.0)).child(div().flex_1().child(paper(24.0, &d.target, 40.0))).child(
                    div().w(px(130.0)).text_size(px(13.0)).text_color(c(if d.skipped || d.miss > 0 { WARN } else { OK })).child(meta),
                ),
            );
        }
        let mut left = div()
            .flex()
            .flex_col()
            .gap(px(8.0))
            .child(small("お題(この式を組み上げる)", DIM))
            .child(paper(sz, &it.target, 84.0))
            .child(small(format!("打つキー ─ 青いキーを打つ({}/{})", self.guide.pos, self.guide.keys.len()), DIM))
            .child(key_line(&self.guide, 22.0));
        if let (Some(w), Some(n)) = (self.guide.wrong, self.guide.next()) {
            left = left.child(div().text_size(px(15.0)).text_color(c(BAD)).child(format!("ミス: {} を打った → {} を打つ", cap(w), cap(n))));
        }
        let left = left
            .child(small("あなた(打つそばから組み上がる)", DIM))
            .child(div().px(px(14.0)).py(px(12.0)).rounded(px(8.0)).bg(c(PANEL)).min_h(px(54.0)).child(source_line(&self.typer.ed, 22.0)))
            .child(paper(sz, &self.typer.ed.text(), 84.0))
            .child(help("青いキーのとおりに打つ(違うキーは入らずミス)  Enter=とばす  Ctrl+H=解説の表示/非表示  Esc=メニュー"));
        let main = if self.hint {
            let panel = hint_panel("打ち方の解説(いまの行が光る)".to_string(), vec![], &it.steps, Some(self.guide.pos));
            div().flex().flex_row().items_start().gap(px(20.0)).child(left.w(px(600.0)).flex_none()).child(div().flex_1().child(panel))
        } else {
            div().flex().flex_col().child(left)
        };
        div().flex().flex_col().gap(px(10.0)).child(done).child(main).into_any_element()
    }

    fn result(&self) -> AnyElement {
        let secs = self.secs();
        let acc = self.score.accuracy();
        let kpm = self.score.kpm(secs);
        let mut col = div().flex().flex_col().gap(px(6.0)).child(
            div().text_size(px(24.0)).text_color(c(OK)).child(format!(
                "ページ完成  ランク {}   {}   {:.0} 打鍵/分   正確さ {:.0}%   ミス {}   最大コンボ {}",
                rank(acc, kpm),
                fmt_time(secs),
                kpm,
                acc,
                self.score.miss,
                self.score.best
            )),
        );
        for d in &self.done {
            let line = keys::parse(d.model).into_iter().map(cap).collect::<Vec<_>>().join(" ");
            col = col.child(
                div().flex().flex_row().items_center().gap(px(12.0)).child(div().w(px(430.0)).child(paper(22.0, &d.target, 40.0))).child(
                    div()
                        .flex()
                        .flex_col()
                        .child(small(
                            format!("{}打  ミス {}{}", d.keys, d.miss, if d.skipped { "  とばした" } else { "" }),
                            if d.skipped || d.miss > 0 { WARN } else { OK },
                        ))
                        .child(div().font_family(MONO).text_size(px(12.0)).text_color(c(DIM)).child(line)),
                ),
            );
        }
        col.child(help("Enter=次のページ   R=もう一度   Esc=メニュー(解説の表示は Ctrl+H で引き継ぎ)")).into_any_element()
    }
}
