//! 窓の本体。メニューと、a/b/c の場面の切り替え、キー入力の受け口。
use crate::dict::Dict;
use crate::page::{Flow, PageGame};
use crate::rhythm::RhythmGame;
use crate::style::*;
use crate::trap::TrapGame;
use crate::ui::help;
use gpui::{div, prelude::*, px, AnyElement, Context, FocusHandle, KeyDownEvent, Window};
use std::rc::Rc;

#[derive(Debug, PartialEq)]
pub enum Start {
    Menu,
    A(usize),
    B,
    C,
}

enum Scene {
    Menu,
    Page(PageGame),
    Trap(TrapGame),
    Rhythm(RhythmGame),
}

pub struct App {
    dict: Rc<Dict>,
    focus: FocusHandle,
    scene: Scene,
}

impl App {
    pub fn new(dict: Rc<Dict>, start: Start, window: &mut Window, cx: &mut Context<Self>) -> App {
        let focus = cx.focus_handle();
        window.focus(&focus, cx);
        let scene = Self::scene_for(&dict, start);
        App { dict, focus, scene }
    }

    /// 撮影用: リズムの時間を手で secs 秒まで進める(以後は自動で進めない)
    pub fn debug_advance(&mut self, secs: f32) {
        if let Scene::Rhythm(g) = &mut self.scene {
            g.manual = true;
            let steps = (secs / 0.03) as usize;
            for i in 1..=steps {
                g.tick_at(i as f32 * 0.03);
            }
        }
    }

    fn scene_for(dict: &Rc<Dict>, start: Start) -> Scene {
        match start {
            Start::Menu => Scene::Menu,
            Start::A(p) => Scene::Page(PageGame::new(dict, p)),
            Start::B => Scene::Trap(TrapGame::new(dict)),
            Start::C => Scene::Rhythm(RhythmGame::new(dict)),
        }
    }

    pub fn key_event(&mut self, ev: &KeyDownEvent, cx: &mut Context<Self>) {
        let next = match &mut self.scene {
            Scene::Menu => match ev.keystroke.key.as_str() {
                "a" | "1" => Some(Self::scene_for(&self.dict, Start::A(0))),
                "b" | "2" => Some(Self::scene_for(&self.dict, Start::B)),
                "c" | "3" => Some(Self::scene_for(&self.dict, Start::C)),
                "escape" => {
                    cx.quit();
                    None
                }
                _ => None,
            },
            Scene::Page(g) => matches!(g.key(ev), Flow::Menu).then_some(Scene::Menu),
            Scene::Trap(g) => matches!(g.key(ev), Flow::Menu).then_some(Scene::Menu),
            Scene::Rhythm(g) => matches!(g.key(ev), Flow::Menu).then_some(Scene::Menu),
        };
        if let Some(s) = next {
            self.scene = s;
        }
    }

    fn menu(&self) -> AnyElement {
        let card = |key: &str, title: &str, body: &str| {
            div()
                .flex()
                .flex_row()
                .items_center()
                .gap(px(18.0))
                .px(px(22.0))
                .py(px(16.0))
                .rounded(px(12.0))
                .bg(c(PANEL))
                .child(div().w(px(54.0)).h(px(54.0)).flex().items_center().justify_center().rounded(px(10.0)).bg(c(PANEL2)).font_family(MONO).text_size(px(30.0)).text_color(c(ACCENT)).child(key.to_string()))
                .child(
                    div()
                        .flex()
                        .flex_col()
                        .gap(px(4.0))
                        .child(div().text_size(px(22.0)).child(title.to_string()))
                        .child(div().text_size(px(14.0)).text_color(c(DIM)).child(body.to_string())),
                )
        };
        div()
            .flex()
            .flex_col()
            .gap(px(16.0))
            .size_full()
            .p(px(40.0))
            .child(div().font_family(MONO).text_size(px(40.0)).text_color(c(FG)).child("snipflow"))
            .child(div().text_size(px(15.0)).text_color(c(DIM)).child(format!("式を打つタイピングゲーム。画面のキーを1打ずつ打つと、Latex Suite 互換の辞書(既定 {} 件)が働いて式が組み上がる。速さ・正確さ・コンボを競う", self.dict.len())))
            .child(card("a", "ページ埋め", "式の列を上から順に打って、1ページを組み上げる。打つキーは画面に出る。打鍵/分・正確さ・ランクで競う。"))
            .child(card("b", "誘爆よけ", "素直に打つと別のものに化ける式を、決まった打ち順(カーソルを動かす・分けて打つ)で打ち切る変則打ち。"))
            .child(card("c", "リズム", "拍に合わせて右から式が流れてくる。判定線に届く前に打ち終える。だんだん速くなる。ミスタイプで PERFECT を逃す。"))
            .child(help("a / b / c のキーで開始   Esc=終了        起動時に `cargo run -- a` のようにも選べる"))
            .into_any_element()
    }
}

impl Render for App {
    fn render(&mut self, window: &mut Window, cx: &mut Context<Self>) -> impl IntoElement {
        if let Scene::Rhythm(g) = &mut self.scene {
            g.tick();
            if !g.over {
                window.request_animation_frame();
            }
        }
        let body = match &self.scene {
            Scene::Menu => self.menu(),
            Scene::Page(g) => g.view(),
            Scene::Trap(g) => g.view(),
            Scene::Rhythm(g) => g.view(),
        };
        div()
            .id("root")
            .track_focus(&self.focus)
            .on_key_down(cx.listener(|this, ev: &KeyDownEvent, _window, cx| {
                this.key_event(ev, cx);
                cx.stop_propagation();
                cx.notify();
            }))
            .size_full()
            .bg(c(BG))
            .text_color(c(FG))
            .font_family(UI)
            .child(body)
    }
}
