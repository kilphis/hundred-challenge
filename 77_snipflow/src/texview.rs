//! tex.rs の木を gpui の部品(flex の箱)に組む。分数・根号・添字・行列を「それっぽく」見せる簡易レンダラ。
use crate::style::MATH;
use crate::symbols::{blackboard, calligraphic};
use crate::tex::{parse, Node};
use gpui::{div, prelude::*, px, AnyElement, FontWeight, Hsla};

pub struct Ink {
    pub fg: Hsla,
    pub bad: Hsla,
}

/// LaTeX の文字列を size(px) の数式として組む。
pub fn math(src: &str, size: f32, ink: &Ink) -> AnyElement {
    node(&parse(src), size, ink)
}

fn txt(s: impl Into<String>, size: f32, italic: bool, bold: bool) -> AnyElement {
    let mut d = div().text_size(px(size)).font_family(MATH).whitespace_nowrap();
    if italic {
        d = d.italic();
    }
    if bold {
        d = d.font_weight(FontWeight::BOLD);
    }
    d.child(s.into()).into_any_element()
}

fn row(children: Vec<AnyElement>) -> AnyElement {
    div().flex().flex_row().items_center().children(children).into_any_element()
}

fn tall(n: &Node) -> bool {
    match n {
        Node::Frac(..) | Node::Matrix(..) | Node::Sqrt(..) => true,
        Node::Big(..) => true,
        Node::Row(v) => v.iter().any(tall),
        Node::Script { base, sup, sub } => tall(base) || sup.as_deref().is_some_and(tall) || sub.as_deref().is_some_and(tall),
        Node::Delim(_, b, _) => tall(b),
        _ => false,
    }
}

fn node(n: &Node, size: f32, ink: &Ink) -> AnyElement {
    let small = (size * 0.7).max(11.0);
    match n {
        Node::Var(s) => div().mx(px(1.0)).child(txt(s.clone(), size, true, false)).into_any_element(),
        Node::Num(s) => txt(s.clone(), size, false, false),
        Node::Ch(s) => {
            let wide = s.chars().count() == 1 && "=+−<>≤≥≠≈∈∉⊂⊆⊃⊇→←⇒⟹∩∪∧∨∼≃≡≪≫∝↦↔⟺×∖∥".contains(s.as_str());
            div().mx(px(if wide { size * 0.2 } else { 0.5 })).child(txt(s.clone(), size, false, false)).into_any_element()
        }
        Node::Text(s) => txt(s.clone(), size, false, false),
        Node::Op(s) => div().mr(px(size * 0.15)).child(txt(s.clone(), size, false, false)).into_any_element(),
        Node::Big(g, _) => txt(g.clone(), size * 1.35, false, false),
        Node::Row(v) => row(v.iter().map(|c| node(c, size, ink)).collect()),
        Node::Space(w) => div().w(px(size * *w)).into_any_element(),
        Node::Bad(s) => div().text_color(ink.bad).child(txt(s.clone(), size, false, false)).into_any_element(),
        Node::Bold(b) => match &**b {
            Node::Var(s) | Node::Num(s) => txt(s.clone(), size, false, true),
            other => node(other, size, ink),
        },
        Node::Bb(s) => txt(s.chars().map(|c| blackboard(c).map(String::from).unwrap_or(c.to_string())).collect::<String>(), size, false, false),
        Node::Cal(s) => txt(s.chars().map(|c| calligraphic(c).map(String::from).unwrap_or(c.to_string())).collect::<String>(), size, true, false),
        Node::Accent(b, c) => match &**b {
            Node::Var(s) | Node::Num(s) => txt(format!("{s}{c}"), size, true, false),
            other => node(&Node::Bar(Box::new(other.clone()), true), size, ink),
        },
        Node::Bar(b, over) => {
            let mut d = div().flex().items_center().px(px(1.0)).child(node(b, size, ink));
            d = if *over { d.border_t_1() } else { d.border_b_1() };
            d.border_color(ink.fg).into_any_element()
        }
        Node::Frac(a, b) => div()
            .flex()
            .flex_col()
            .items_center()
            .mx(px(size * 0.1))
            .child(div().px(px(3.0)).child(node(a, small.max(size * 0.85), ink)))
            .child(div().h(px(1.0)).w_full().bg(ink.fg))
            .child(div().px(px(3.0)).child(node(b, small.max(size * 0.85), ink)))
            .into_any_element(),
        Node::Sqrt(idx, b) => {
            let mut parts = Vec::new();
            if let Some(i) = idx {
                parts.push(div().mb(px(size * 0.5)).child(node(i, small * 0.8, ink)).into_any_element());
            }
            parts.push(txt("√", size * 1.1, false, false));
            parts.push(div().border_t_1().border_color(ink.fg).px(px(2.0)).child(node(b, size, ink)).into_any_element());
            row(parts)
        }
        Node::Script { base, sup, sub } => {
            if let Node::Big(g, true) = &**base {
                // 上下に付く(和・積)
                return div()
                    .flex()
                    .flex_col()
                    .items_center()
                    .mx(px(2.0))
                    .child(sup.as_ref().map_or(div().h(px(small)).into_any_element(), |s| node(s, small, ink)))
                    .child(txt(g.clone(), size * 1.35, false, false))
                    .child(sub.as_ref().map_or(div().h(px(small)).into_any_element(), |s| node(s, small, ink)))
                    .into_any_element();
            }
            if let Node::Op(name) = &**base {
                if name == "lim" {
                    return div()
                        .flex()
                        .flex_col()
                        .items_center()
                        .mr(px(3.0))
                        .child(txt("lim", size, false, false))
                        .child(sub.as_ref().map_or(div().h(px(small)).into_any_element(), |s| node(s, small, ink)))
                        .into_any_element();
                }
            }
            let h = if tall(base) { size * 2.0 } else { size * 1.35 };
            let mut col = div().flex().flex_col().h(px(h)).ml(px(1.0));
            col = match (sup, sub) {
                (Some(_), Some(_)) => col.justify_between(),
                (Some(_), None) => col.justify_start(),
                _ => col.justify_end(),
            };
            if let Some(s) = sup {
                col = col.child(node(s, small, ink));
            }
            if let Some(s) = sub {
                col = col.child(node(s, small, ink));
            }
            row(vec![node(base, size, ink), col.into_any_element()])
        }
        Node::Delim(l, b, r) => {
            let k = if tall(b) { 1.8 } else { 1.0 };
            let g = |s: &String| txt(s.clone(), size * k, false, false);
            row(vec![g(l), node(b, size, ink), g(r)])
        }
        Node::Matrix(rows, l, r) => {
            let k = 1.0 + 0.55 * (rows.len().saturating_sub(1)) as f32;
            let grid = div().flex().flex_col().gap(px(size * 0.2)).children(rows.iter().map(|r| {
                div().flex().flex_row().gap(px(size * 0.9)).children(r.iter().map(|c| node(c, size, ink))).into_any_element()
            }));
            row(vec![
                txt(*l, size * k, false, false),
                div().px(px(3.0)).child(grid).into_any_element(),
                txt(*r, size * k, false, false),
            ])
        }
    }
}
