//! b: 誘爆よけ。辞書が勝手に展開して式が化ける罠を、決まった打ち順(カーソルを動かす・分けて打つ)で避けながら、
//! 画面の「打つキー」を1打ずつ打ち切るタイピング。素直に打つと何に化けるかは赤で先に見せる。
use crate::defs::TRAPS;
use crate::dict::Dict;
use crate::editor::norm;
use crate::guide::{cap, rank, Guide, Hit, Score};
use crate::hint::{explain, Step};
use crate::keys;
use crate::page::Flow;
use crate::rng::Rng;
use crate::style::*;
use crate::typer::{map_key, Lab, Typer};
use crate::ui::*;
use gpui::{div, prelude::*, px, AnyElement, KeyDownEvent};
use std::{rc::Rc, time::Instant};

struct Round {
    ti: usize,
    miss: u32,
    keys: u32,
    secs: f32,
    gave_up: bool,
}

pub struct TrapGame {
    dict: Rc<Dict>,
    order: Vec<usize>,
    idx: usize,
    typer: Typer,
    guide: Guide,
    score: Score,
    round_miss: u32,
    results: Vec<Round>,
    cleared: bool,
    t_round: Option<Instant>,
    hint: bool,
    steps: Vec<Vec<Step>>,
    greedy: Vec<String>,
    /// 試し打ち(Ctrl+T)。入っている間は採点せず、時計も止める
    lab: Option<Lab>,
    lab_since: Option<Instant>,
}

impl TrapGame {
    pub fn new(dict: &Rc<Dict>) -> TrapGame {
        let mut order: Vec<usize> = (0..TRAPS.len()).collect();
        Rng::new().shuffle(&mut order);
        let guide = Guide::new(TRAPS[order[0]].dodge);
        TrapGame {
            dict: dict.clone(),
            order,
            idx: 0,
            typer: Typer::new(dict),
            guide,
            score: Score::default(),
            round_miss: 0,
            results: Vec::new(),
            cleared: false,
            t_round: None,
            hint: true,
            steps: TRAPS.iter().map(|t| explain(dict, t.dodge)).collect(),
            greedy: TRAPS.iter().map(|t| keys::run(dict, t.greedy).text()).collect(),
            lab: None,
            lab_since: None,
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
    fn round_secs(&self) -> f32 {
        // 試し打ちの間は時計を止める
        self.t_round.map_or(0.0, |t| self.lab_since.unwrap_or_else(Instant::now).duration_since(t).as_secs_f32())
    }
    /// ここまでの合計時間(終わったラウンド+いまのラウンド)
    fn secs(&self) -> f32 {
        self.results.iter().map(|r| r.secs).sum::<f32>() + if self.cleared { 0.0 } else { self.round_secs() }
    }
    fn close_round(&mut self, gave_up: bool) {
        let secs = self.round_secs();
        self.results.push(Round { ti: self.order[self.idx], miss: self.round_miss, keys: self.typer.keys, secs, gave_up });
        if gave_up {
            self.score.combo = 0;
        }
        self.cleared = true;
    }

    /// 試し打ちの出入り。入るたびに空から。出るとき、中にいた分だけ時計を戻す。
    fn toggle_lab(&mut self) {
        if self.lab.take().is_some() {
            if let (Some(t), Some(s)) = (self.t_round, self.lab_since.take()) {
                self.t_round = Some(t + s.elapsed());
            }
            self.lab_since = None;
        } else {
            self.lab = Some(Lab::new(&self.dict));
            self.lab_since = Some(Instant::now());
        }
    }

    pub fn key(&mut self, ev: &KeyDownEvent) -> Flow {
        let ks = &ev.keystroke;
        if ks.modifiers.control && ks.key == "h" {
            self.hint = !self.hint; // 解説の表示・非表示
            return Flow::Stay;
        }
        if ks.modifiers.control && ks.key == "t" && !self.finished() {
            self.toggle_lab();
            return Flow::Stay;
        }
        if let Some(lab) = &mut self.lab {
            // 試し打ち中: どのキーも入る。Esc で本番に戻る
            if ks.key == "escape" {
                self.toggle_lab();
            } else if let Some(k) = map_key(ks) {
                lab.press(k);
            }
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
                    self.round_miss = 0;
                    self.typer.reset();
                    self.t_round = None;
                    if !self.finished() {
                        self.guide = Guide::new(TRAPS[self.order[self.idx]].dodge);
                    }
                } else if self.t_round.is_some() {
                    self.close_round(true); // とばす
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
            match self.guide.press(k) {
                Hit::Miss => {
                    self.score.miss();
                    self.round_miss += 1;
                }
                h => {
                    self.score.hit();
                    self.typer.press(k, None);
                    if h == Hit::Done {
                        self.close_round(false);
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
            .child(div().text_size(px(20.0)).text_color(c(ACCENT)).child(format!("b  誘爆よけ ─ 問 {}/{}", (self.idx + 1).min(self.order.len()), self.order.len())))
            .child(div().flex_1())
            .child(pill("ミス", self.score.miss.to_string(), if self.score.miss > 0 { WARN } else { OK }));
        for p in perf(&self.score, self.secs()) {
            head = head.child(p);
        }
        let body = match (&self.lab, self.finished()) {
            (_, true) => self.result(),
            (Some(lab), _) => self.lab_view(lab),
            _ => self.play(),
        };
        div().flex().flex_col().gap(px(14.0)).size_full().p(px(22.0)).child(head).child(body).into_any_element()
    }

    fn play(&self) -> AnyElement {
        let ti = self.order[self.idx];
        let t = &TRAPS[ti];
        let mut col = div()
            .flex()
            .flex_col()
            .gap(px(8.0))
            .child(small("お題(この式を組み上げる)", DIM))
            .child(paper(40.0, t.target, 96.0))
            .child(div().px(px(12.0)).py(px(8.0)).rounded(px(8.0)).bg(c(0x2a1c24)).flex().flex_col().gap(px(2.0))
                .child(small(format!("罠: {}", t.why), FG))
                .child(small(format!("素直に打つと → {}   (だから、打ち順を変える)", self.greedy[ti]), BAD)))
            .child(small(format!("打つキー ─ 青いキーを打つ({}/{})   黄色=カーソルを動かすキー", self.guide.pos, self.guide.keys.len()), DIM))
            .child(key_line(&self.guide, 24.0));
        if let (Some(w), Some(n)) = (self.guide.wrong, self.guide.next()) {
            col = col.child(div().text_size(px(15.0)).text_color(c(BAD)).child(format!("ミス: {} を打った → {} を打つ", cap(w), cap(n))));
        }
        col = col
            .child(small("あなた(打つそばから組み上がる)", DIM))
            .child(div().px(px(14.0)).py(px(12.0)).rounded(px(8.0)).bg(c(PANEL)).min_h(px(54.0)).child(source_line(&self.typer.ed, 24.0)))
            .child(paper(40.0, &self.typer.ed.text(), 96.0));
        if self.cleared {
            let r = self.results.last().unwrap();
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
                        .child(div().text_size(px(20.0)).text_color(c(if r.gave_up || r.miss > 0 { WARN } else { OK })).child(if r.gave_up {
                            "とばした".to_string()
                        } else if r.miss == 0 {
                            format!("クリア!  ノーミス  {}", fmt_time(r.secs))
                        } else {
                            format!("クリア  ミス {}  {}", r.miss, fmt_time(r.secs))
                        }))
                        .child(small(format!("罠の正体: {}", t.why), FG)),
                )
                .child(help("Enter=次の問題   Ctrl+T=試し打ち   Esc=メニュー"));
        } else {
            col = col.child(help("青いキーのとおりに打つ(違うキーは入らずミス)  Enter=とばす  Ctrl+T=試し打ち  Ctrl+H=解説の表示/非表示  Esc=メニュー"));
        }
        if self.hint {
            let active = (!self.cleared).then_some(self.guide.pos);
            let panel = hint_panel(format!("打ち方の解説({}打。いまの行が光る)", self.guide.keys.len()), vec![], &self.steps[ti], active);
            div().flex().flex_row().items_start().gap(px(20.0)).child(col.w(px(600.0)).flex_none()).child(div().flex_1().child(panel)).into_any_element()
        } else {
            col.into_any_element()
        }
    }

    /// 試し打ちの画面: 素直に打って化けるところと、その先を見る。
    fn lab_view(&self, lab: &Lab) -> AnyElement {
        let t = &TRAPS[self.order[self.idx]];
        let same = norm(&lab.typer.ed.text()) == norm(t.target);
        let mut log = div().flex().flex_col().gap(px(4.0)).px(px(14.0)).py(px(10.0)).rounded(px(8.0)).bg(c(0x2a1c24)).min_h(px(92.0));
        if lab.log.is_empty() {
            log = log.child(small("まだ何も起きていない。まず素直に打ってみる(上の「素直に打つなら」のとおり)", DIM));
        }
        for l in lab.log.iter().rev().take(6).rev() {
            log = log.child(div().text_size(px(16.0)).text_color(c(WARN)).child(l.clone()));
        }
        div()
            .flex()
            .flex_col()
            .gap(px(8.0))
            .child(div().text_size(px(18.0)).text_color(c(WARN)).child("試し打ち ─ 何を打ってもよい(採点なし・時計も止まっている)"))
            .child(small("お題(これを組み上げるのが本番)", DIM))
            .child(paper(32.0, t.target, 70.0))
            .child(small(format!("素直に打つなら: {}     罠: {}", t.greedy, t.why), BAD))
            .child(small("打ったもの(打つそばから組み上がる)", DIM))
            .child(div().px(px(14.0)).py(px(12.0)).rounded(px(8.0)).bg(c(PANEL)).min_h(px(54.0)).child(source_line(&lab.typer.ed, 24.0)))
            .child(paper(40.0, &lab.typer.ed.text(), 96.0))
            .child(small(if same { "お題と同じ式になった" } else { "お題とは違う式 ─ 辞書が何をしたかは下の記録" }, if same { OK } else { BAD }))
            .child(small("起きたこと(辞書が展開した記録)", DIM))
            .child(log)
            .child(help("Ctrl+Z / Backspace で戻せる   Esc か Ctrl+T で本番に戻る(ミス・時間には響かない)"))
            .into_any_element()
    }

    fn result(&self) -> AnyElement {
        let gave: usize = self.results.iter().filter(|r| r.gave_up).count();
        let secs = self.secs();
        let (acc, kpm) = (self.score.accuracy(), self.score.kpm(secs));
        let mut col = div().flex().flex_col().gap(px(6.0)).child(
            div().text_size(px(26.0)).text_color(c(OK)).child(format!(
                "全問おしまい  ランク {}   {}   {:.0} 打鍵/分   正確さ {:.0}%   ミス {}   とばした {}   最大コンボ {}",
                rank(acc, kpm),
                fmt_time(secs),
                kpm,
                acc,
                self.score.miss,
                gave,
                self.score.best
            )),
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
                        format!("ミス {}  {}打  {}{}", r.miss, r.keys, fmt_time(r.secs), if r.gave_up { "  とばした" } else { "" }),
                        if r.miss == 0 && !r.gave_up { OK } else { WARN },
                    )),
            );
        }
        col.child(help("Enter または R=もう一度(順番はシャッフル)   Esc=メニュー")).into_any_element()
    }
}
