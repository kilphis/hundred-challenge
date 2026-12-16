//! お手本の分解: 打鍵の台本を「打つキー → 何が出るか」の行にする(打っている最中に見せる用)。
use crate::dict::{parse_template, Dict};
use crate::editor::{Editor, Ev, Key};
use crate::keys;
use std::rc::Rc;

#[derive(Clone)]
pub struct Step {
    /// 打つキー(キーキャップ風に空白区切り)
    pub keys: String,
    /// 何が起きたか
    pub label: String,
    /// 展開で出てきたもの(無ければ空)
    pub out: String,
}

fn cap(k: Key) -> String {
    match k {
        Key::Char(' ') => "␣".into(),
        Key::Char(c) => c.to_string(),
        Key::Tab => "⇥".into(),
        Key::Back => "⌫".into(),
        Key::Left => "←".into(),
        Key::Right => "→".into(),
        Key::Home => "Home".into(),
        Key::End => "End".into(),
        Key::Undo => "⌘Z".into(),
    }
}

/// `$0` などの穴の記号を除いて、1行で見せる形にする。
fn shown(text: &str) -> String {
    parse_template(text).0.into_iter().collect::<String>().replace('\n', " ")
}

pub fn explain(dict: &Rc<Dict>, script: &str) -> Vec<Step> {
    let mut ed = Editor::new(dict.clone());
    let mut steps: Vec<Step> = Vec::new();
    let mut chunk: Vec<String> = Vec::new();
    for k in keys::parse(script) {
        chunk.push(cap(k));
        for ev in ed.press(k) {
            let (label, out) = match ev {
                Ev::Expand { auto, text, .. } => (if auto { "自動で展開" } else { "Tab で展開" }, shown(&text)),
                Ev::Fraction(t) => ("自動分数", shown(&t)),
                Ev::Jump => ("次の穴へ", String::new()),
                Ev::Skip => ("閉じ括弧を越える", String::new()),
                Ev::Undo => ("取り消し", String::new()),
            };
            if label == "次の穴へ" && chunk.len() == 1 {
                if let Some(last) = steps.last_mut().filter(|l| l.label == "次の穴へ") {
                    last.keys.push_str(" ⇥"); // 続けて Tab を押すところはまとめる
                    chunk.clear();
                    continue;
                }
            }
            steps.push(Step { keys: chunk.join(" "), label: label.into(), out });
            chunk.clear();
        }
    }
    if !chunk.is_empty() {
        steps.push(Step { keys: chunk.join(" "), label: "そのまま打つ".into(), out: String::new() });
    }
    steps
}
