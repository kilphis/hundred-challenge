//! b: 誘爆よけ。辞書が勝手に展開して式が化ける罠を、打つ順番やカーソルの位置で避けて、お題を打ち切る。
use crate::defs::TRAPS;
use crate::dict::Dict;
use crate::editor::norm;
use crate::hint::{explain, Step};
use crate::keys;
use crate::page::Flow;
use crate::rng::Rng;
use crate::style::*;
use crate::typer::{map_key, Typer};
use crate::ui::*;
use gpui::{div, prelude::*, px, AnyElement, KeyDownEvent};
use std::{rc::Rc, time::Instant};

struct Round {
    ti: usize,
    bursts: u32,
    undos: u32,
    keys: u32,
    secs: f32,
    gave_up: bool,
}

pub struct TrapGame {
    dict: Rc<Dict>,
    order: Vec<usize>,
    idx: usize,
    typer: Typer,
    results: Vec<Round>,
    cleared: bool,
    t_round: Option<Instant>,
    hint: bool,
    steps: Vec<Vec<Step>>,
    greedy: Vec<String>,
}

impl TrapGame {
    pub fn new(dict: &Rc<Dict>) -> TrapGame {
        let mut order: Vec<usize> = (0..TRAPS.len()).collect();
        Rng::new().shuffle(&mut order);
        TrapGame {
            dict: dict.clone(),
            order,
            idx: 0,
            typer: Typer::new(dict),
            results: Vec::new(),
            cleared: false,
            t_round: None,
            hint: true,
            steps: TRAPS.iter().map(|t| explain(dict, t.dodge)).collect(),
            greedy: TRAPS.iter().map(|t| keys::run(dict, t.greedy).text()).collect(),
        }
    }
    fn restart(&mut self) {
        let h = self.hint;
        *self = TrapGame::new(&self.dict.clone());
        self.hint = h;
    }
    fn finished(&self) -> bool {
        self.idx >= self.order.len()
    }
    fn close_round(&mut self, gave_up: bool) {
        let secs = self.t_round.map_or(0.0, |t| t.elapsed().as_secs_f32());
        let (b, u, k) = (self.typer.bursts, self.typer.undos, self.typer.keys);
        self.results.push(Round { ti: self.order[self.idx], bursts: b, undos: u, keys: k, secs, gave_up });
        self.cleared = true;
    }

    pub fn key(&mut self, ev: &KeyDownEvent) -> Flow {
        let ks = &ev.keystroke;
        if ks.modifiers.control && ks.key == "h" {
            self.hint = !self.hint; // お手本の表示・非表示
            return Flow::Stay;
        }
        match ks.key.as_str() {
            "escape" => return Flow::Menu,
            "enter" => {
                if self.finished() {
                    self.restart();
                } else if self.cleared {
                    self.idx += 1;
                    self.cleared = false;
                    self.typer.reset();
                    self.typer.flash = None;
                    self.t_round = None;
                } else if self.t_round.is_some() {
                    self.close_round(true); // あきらめ(お手本が出る)
                }
                return Flow::Stay;
            }
            "r" if self.finished() => {
                self.restart();
                return Flow::Stay;
            }
            _ => {}
        }
        if self.finished() || self.cleared {
            return Flow::Stay;
        }
        if let Some(k) = map_key(ks) {
            self.t_round.get_or_insert_with(Instant::now);
            let target = TRAPS[self.order[self.idx]].target;
            self.typer.press(k, Some(target));
            if norm(&self.typer.ed.text()) == norm(target) {
                self.close_round(false);
            }
        }
        Flow::Stay
    }

    pub fn view(&self) -> AnyElement {
        let total: u32 = self.results.iter().map(|r| r.bursts).sum();
        let head = div()
            .flex()
            .flex_row()
            .items_center()
            .gap(px(10.0))
            .child(div().text_size(px(20.0)).text_color(c(ACCENT)).child(format!("b  誘爆よけ ─ 問 {}/{}", (self.idx + 1).min(self.order.len()), self.order.len())))
            .child(div().flex_1())
            .child(pill("誘爆(今回)", self.typer.bursts.to_string(), if self.typer.bursts > 0 { BAD } else { OK }))
            .child(pill("誘爆(合計)", (total + self.typer.bursts).to_string(), if total > 0 { WARN } else { FG }))
            .child(pill("打鍵", self.typer.keys.to_string(), FG));
        let body = if self.finished() { self.result() } else { self.play() };
        div().flex().flex_col().gap(px(14.0)).size_full().p(px(22.0)).child(head).child(body).into_any_element()
    }

    fn play(&self) -> AnyElement {
        let t = &TRAPS[self.order[self.idx]];
        let mut col = div()
            .flex()
            .flex_col()
            .gap(px(8.0))
            .child(small("お題 ─ この式を打ち上げる。辞書が勝手に展開して化けたら『誘爆』(お題から外れた展開)", DIM))
            .child(paper(40.0, t.target, 96.0))
            .child(div().font_family(MONO).text_size(px(18.0)).text_color(c(FG)).child(t.target.to_string()))
            .child(small("あなた", DIM))
            .child(div().px(px(14.0)).py(px(12.0)).rounded(px(8.0)).bg(c(PANEL)).min_h(px(54.0)).child(source_line(&self.typer.ed, 24.0)))
            .child(paper(40.0, &self.typer.ed.text(), 96.0));
        if let Some((msg, at)) = &self.typer.flash {
            if at.elapsed().as_secs_f32() < 3.0 {
                col = col.child(div().px(px(14.0)).py(px(8.0)).rounded(px(8.0)).bg(c(0x3a1f28)).text_color(c(BAD)).text_size(px(18.0)).child(msg.clone()));
            }
        }
        if self.cleared {
            let r = self.results.last().unwrap();
            let guide = keys::parse(t.dodge).len();
            col = col
                .child(
                    div()
                        .flex()
                        .flex_col()
                        .gap(px(4.0))
                        .px(px(14.0))
                        .py(px(10.0))
                        .rounded(px(8.0))
                        .bg(c(PANEL2))
                        .child(div().text_size(px(20.0)).text_color(c(if r.gave_up { BAD } else if r.bursts == 0 { OK } else { WARN })).child(if r.gave_up {
                            "あきらめ".to_string()
                        } else if r.bursts == 0 && r.undos == 0 {
                            format!("クリア!  誘爆なし・やり直しなし  {}", fmt_time(r.secs))
                        } else {
                            format!("クリア  誘爆 {}  やり直し {}  {}", r.bursts, r.undos, fmt_time(r.secs))
                        }))
                        .child(small(format!("罠の正体: {}", t.why), FG))
                        .child(small(format!("避け方の一例({guide}打): {}", t.dodge), DIM)),
                )
                .child(help("Enter=次の問題   Esc=メニュー"));
        } else {
            col = col.child(help("Tab=展開・次の穴  ⌘Z=やり直し  ←→=カーソル  Enter=あきらめる  Ctrl+H=お手本の表示/非表示  Esc=メニュー"));
        }
        if self.hint {
            let ti = self.order[self.idx];
            let extra = vec![small(format!("罠の正体: {}", t.why), FG), small(format!("素直に打つと → {}", self.greedy[ti]), BAD)];
            let panel = hint_panel(format!("お手本 ─ 誘爆を避ける打ち方の一例({}打)", keys::parse(t.dodge).len()), extra, &self.steps[ti]);
            div().flex().flex_row().items_start().gap(px(20.0)).child(col.w(px(600.0)).flex_none()).child(div().flex_1().child(panel)).into_any_element()
        } else {
            col.into_any_element()
        }
    }

    fn result(&self) -> AnyElement {
        let bursts: u32 = self.results.iter().map(|r| r.bursts).sum();
        let undos: u32 = self.results.iter().map(|r| r.undos).sum();
        let gave: usize = self.results.iter().filter(|r| r.gave_up).count();
        let rank = if bursts == 0 && undos == 0 && gave == 0 { "S" } else if bursts <= 2 && gave == 0 { "A" } else if bursts <= 5 { "B" } else { "C" };
        let mut col = div().flex().flex_col().gap(px(6.0)).child(
            div().text_size(px(26.0)).text_color(c(OK)).child(format!("全問おしまい  ランク {rank}   誘爆 {bursts}  やり直し {undos}  あきらめ {gave}")),
        );
        for r in &self.results {
            let t = &TRAPS[r.ti];
            col = col.child(
                div()
                    .flex()
                    .flex_row()
                    .items_center()
                    .gap(px(12.0))
                    .child(div().w(px(420.0)).child(paper(22.0, t.target, 40.0)))
                    .child(small(
                        format!("誘爆 {}  やり直し {}  打鍵 {}  {}{}", r.bursts, r.undos, r.keys, fmt_time(r.secs), if r.gave_up { "  あきらめ" } else { "" }),
                        if r.bursts == 0 && !r.gave_up { OK } else { WARN },
                    )),
            );
        }
        col.child(help("Enter または R=もう一度(順番はシャッフル)   Esc=メニュー")).into_any_element()
    }
}
