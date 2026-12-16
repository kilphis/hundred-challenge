//! c: リズム。拍に合わせて右から式が流れてくる。判定線に届く前に打ち終える。
use crate::defs::{all_items, Item};
use crate::dict::Dict;
use crate::editor::{norm, Key};
use crate::hint::Step;
use crate::page::Flow;
use crate::rng::Rng;
use crate::style::*;
use crate::typer::{map_key, Typer};
use crate::ui::*;
use gpui::{div, prelude::*, px, AnyElement, KeyDownEvent};
use std::{rc::Rc, time::Instant};

const LANE_W: f32 = 1000.0;
const LANE_H: f32 = 300.0;
const JUDGE_X: f32 = 120.0;
const START_X: f32 = 960.0;

struct Note {
    target: String,
    model_keys: usize,
    x: f32,
    slot: usize,
    done_at: Option<f32>,
    verdict: &'static str,
    steps: Vec<Step>,
}

pub struct RhythmGame {
    dict: Rc<Dict>,
    pool: Vec<Item>,
    rng: Rng,
    t0: Instant,
    now: f32,
    notes: Vec<Note>,
    typer: Typer,
    score: u32,
    combo: u32,
    best: u32,
    lives: i32,
    cleared: u32,
    next_spawn: f32,
    spawned: usize,
    msg: Option<(&'static str, f32, u32)>,
    pub over: bool,
    /// 撮影用: true のあいだは tick() が時間を進めない
    pub manual: bool,
    hint: bool,
}

impl RhythmGame {
    pub fn new(dict: &Rc<Dict>) -> RhythmGame {
        RhythmGame {
            dict: dict.clone(),
            pool: all_items(dict),
            rng: Rng::new(),
            t0: Instant::now(),
            now: 0.0,
            notes: Vec::new(),
            typer: Typer::new(dict),
            score: 0,
            combo: 0,
            best: 0,
            lives: 3,
            cleared: 0,
            next_spawn: 1.0,
            spawned: 0,
            msg: None,
            over: false,
            manual: false,
            hint: true,
        }
    }
    fn level(&self) -> u32 {
        (self.cleared / 4).min(12)
    }
    fn speed(&self) -> f32 {
        62.0 + 9.0 * self.level() as f32
    }
    fn beat(&self) -> f32 {
        60.0 / (96.0 + 6.0 * self.level() as f32)
    }
    fn active(&self) -> Option<usize> {
        self.notes.iter().position(|n| n.done_at.is_none())
    }

    /// 1コマ進める(描画のたびに呼ぶ)
    pub fn tick(&mut self) {
        if !self.manual {
            self.tick_at(self.t0.elapsed().as_secs_f32());
        }
    }

    pub fn tick_at(&mut self, t: f32) {
        let dt = (t - self.now).min(0.1);
        self.now = t;
        if self.over {
            return;
        }
        if t >= self.next_spawn {
            let max_len = 8 + 3 * self.level() as usize;
            let cands: Vec<usize> = (0..self.pool.len()).filter(|&i| self.pool[i].model_keys <= max_len).collect();
            let it = &self.pool[cands[self.rng.below(cands.len())]];
            self.notes.push(Note { target: it.target.clone(), model_keys: it.model_keys, x: START_X, slot: self.spawned % 3, done_at: None, verdict: "", steps: it.steps.clone() });
            self.spawned += 1;
            self.next_spawn = t + 4.0 * self.beat();
        }
        let v = self.speed();
        for n in self.notes.iter_mut().filter(|n| n.done_at.is_none()) {
            n.x -= v * dt;
        }
        self.notes.retain(|n| n.done_at.is_none_or(|d| t - d < 0.6));
        while let Some(i) = self.notes.iter().position(|n| n.done_at.is_none() && n.x <= JUDGE_X) {
            let was_active = self.active() == Some(i);
            self.notes.remove(i);
            self.lives -= 1;
            self.combo = 0;
            self.msg = Some(("MISS", t, BAD));
            if was_active {
                self.typer.reset();
            }
            if self.lives <= 0 {
                self.over = true;
            }
        }
    }

    pub fn key(&mut self, ev: &KeyDownEvent) -> Flow {
        let ks = &ev.keystroke;
        if ks.modifiers.control && ks.key == "h" {
            self.hint = !self.hint; // お手本の表示・非表示
            return Flow::Stay;
        }
        match ks.key.as_str() {
            "escape" => return Flow::Menu,
            "r" if self.over => {
                let h = self.hint;
                *self = RhythmGame::new(&self.dict.clone());
                self.hint = h;
                return Flow::Stay;
            }
            _ => {}
        }
        if self.over {
            return Flow::Stay;
        }
        if let (Some(k), Some(i)) = (map_key(ks), self.active()) {
            if self.typer.ed.text().is_empty() && matches!(k, Key::Char(')' | ']' | '}')) {
                return Flow::Stay; // 前の式の閉じ括弧が余って次の式に入らないように
            }
            self.typer.press(k, None);
            if norm(&self.typer.ed.text()) == norm(&self.notes[i].target) {
                let frac = ((self.notes[i].x - JUDGE_X) / (START_X - JUDGE_X)).clamp(0.0, 1.0);
                let (verdict, bonus, col) = if frac >= 0.55 { ("PERFECT", 100, OK) } else if frac >= 0.3 { ("GREAT", 50, ACCENT) } else { ("GOOD", 10, WARN) };
                self.combo += 1;
                self.best = self.best.max(self.combo);
                self.score += 100 + 12 * self.notes[i].model_keys as u32 + bonus + 5 * self.combo;
                self.cleared += 1;
                self.notes[i].done_at = Some(self.now);
                self.notes[i].verdict = verdict;
                self.msg = Some((verdict, self.now, col));
                self.typer.reset();
            }
        }
        Flow::Stay
    }

    pub fn view(&self) -> AnyElement {
        let head = div()
            .flex()
            .flex_row()
            .items_center()
            .gap(px(10.0))
            .child(div().text_size(px(20.0)).text_color(c(ACCENT)).child("c  リズム"))
            .child(div().flex_1())
            .child(pill("SCORE", self.score.to_string(), FG))
            .child(pill("COMBO", self.combo.to_string(), if self.combo >= 5 { OK } else { FG }))
            .child(pill("LIFE", "♥".repeat(self.lives.max(0) as usize), BAD))
            .child(pill("LEVEL", self.level().to_string(), WARN));
        let beat = self.beat();
        let pulse = 1.0 - (self.now / beat).fract();
        let mut lane = div().relative().w(px(LANE_W)).h(px(LANE_H)).rounded(px(10.0)).bg(c(PANEL)).overflow_hidden();
        lane = lane.child(div().absolute().left(px(JUDGE_X - 3.0)).top(px(0.0)).w(px(3.0)).h(px(LANE_H)).bg(c(ACCENT)).opacity(0.35 + 0.65 * pulse));
        let active = self.active();
        for (i, n) in self.notes.iter().enumerate() {
            let age = n.done_at.map_or(0.0, |d| self.now - d);
            let top = 14.0 + n.slot as f32 * 94.0 - age * 50.0;
            let mut card = div().absolute().left(px(n.x)).top(px(top)).opacity(1.0 - age / 0.6).child(paper(28.0, &n.target, 70.0));
            if Some(i) == active {
                card = card.border_2().border_color(c(ACCENT)).rounded(px(12.0));
            }
            lane = lane.child(card);
        }
        let mut col = div().flex().flex_col().gap(px(10.0)).child(lane);
        if let Some((m, at, color)) = self.msg {
            if self.now - at < 0.8 {
                col = col.child(div().text_size(px(26.0)).text_color(c(color)).child(m));
            }
        }
        if self.over {
            col = col
                .child(div().text_size(px(30.0)).text_color(c(BAD)).child("GAME OVER"))
                .child(small(format!("スコア {}   式 {} 個   最大コンボ {}   到達レベル {}", self.score, self.cleared, self.best, self.level()), FG))
                .child(help("R=もう一度   Esc=メニュー"));
        } else {
            let mut left = div().flex().flex_col().gap(px(10.0));
            if let Some(i) = active {
                left = left.child(div().font_family(MONO).text_size(px(16.0)).text_color(c(DIM)).child(format!("いま打つ: {}", self.notes[i].target.trim())));
            }
            left = left
                .child(div().px(px(14.0)).py(px(12.0)).rounded(px(8.0)).bg(c(PANEL)).min_h(px(54.0)).child(source_line(&self.typer.ed, 22.0)))
                .child(help("判定線(青)に左端が届く前に打ち終える。早いほど高得点。Tab=展開・次の穴  ⌘Z=やり直し  Ctrl+H=お手本の表示/非表示  Esc=メニュー"));
            match active.filter(|_| self.hint) {
                Some(i) => {
                    let n = &self.notes[i];
                    let panel = hint_panel(format!("お手本(いま打つ式)─ 一例です"), vec![], &n.steps);
                    col = col.child(div().flex().flex_row().items_start().gap(px(20.0)).child(left.w(px(500.0)).flex_none()).child(div().flex_1().child(panel)));
                }
                None => col = col.child(left),
            }
        }
        div().flex().flex_col().gap(px(14.0)).size_full().p(px(22.0)).child(head).child(col).into_any_element()
    }
}
