//! 窓のキー入力 → エディタのキー。打鍵・やり直し・誘爆の数え方。
use crate::dict::{parse_template, Dict};
use crate::editor::{norm, Editor, Ev, Key};
use gpui::Keystroke;
use std::rc::Rc;
use std::time::Instant;

pub fn map_key(ks: &Keystroke) -> Option<Key> {
    let m = &ks.modifiers;
    if (m.platform || m.control) && ks.key == "z" {
        return Some(Key::Undo);
    }
    match ks.key.as_str() {
        "tab" => return Some(Key::Tab),
        "backspace" => return Some(Key::Back),
        "left" => return Some(Key::Left),
        "right" => return Some(Key::Right),
        "home" => return Some(Key::Home),
        "end" => return Some(Key::End),
        "space" => return Some(Key::Char(' ')),
        _ => {}
    }
    if m.platform || m.control {
        return None;
    }
    let s = ks.key_char.as_deref()?;
    let mut cs = s.chars();
    match (cs.next(), cs.next()) {
        (Some(c), None) if !c.is_control() => Some(Key::Char(c)),
        _ => None,
    }
}

pub struct Typer {
    pub ed: Editor,
    pub keys: u32,
    pub undos: u32,
    pub bursts: u32,
    pub flash: Option<(String, Instant)>,
}

impl Typer {
    pub fn new(dict: &Rc<Dict>) -> Typer {
        Typer { ed: Editor::new(dict.clone()), keys: 0, undos: 0, bursts: 0, flash: None }
    }
    /// 1行ぶんの数え直し(エディタも空にする)
    pub fn reset(&mut self) {
        self.ed.clear();
        self.keys = 0;
        self.undos = 0;
        self.bursts = 0;
    }
    /// target を渡すと、自動展開がお題から外れたとき「誘爆」として数える。
    pub fn press(&mut self, key: Key, target: Option<&str>) -> Vec<Ev> {
        self.keys += 1;
        let evs = self.ed.press(key);
        for ev in &evs {
            match ev {
                Ev::Undo => self.undos += 1,
                Ev::Expand { auto: true, text, .. } => {
                    if target.is_some_and(|t| !on_track(&self.ed.text_outside_stops(), t)) {
                        self.bursts += 1;
                        let shown: String = parse_template(text).0.into_iter().collect();
                        self.flash = Some((format!("誘爆!  {}  に化けた", shown.replace('\n', " ").trim()), Instant::now()));
                    }
                }
                _ => {}
            }
        }
        evs
    }
}

/// 打った文字列が、まだお題に向かっているか(お題の部分列か)。
pub fn on_track(typed: &str, target: &str) -> bool {
    let (t, g) = (norm(typed), norm(target));
    let mut it = g.chars();
    t.chars().all(|c| it.any(|x| x == c))
}

/// 試し打ち(誘爆よけの「素直に打ったらどうなるか」)。採点なし・どのキーも入る。
/// 辞書が何を展開したかを1行ずつ記録して、化けたあとの続きも打って見られるようにする。
pub struct Lab {
    pub typer: Typer,
    /// 起きたことの記録(新しいものが後ろ)
    pub log: Vec<String>,
}

impl Lab {
    pub fn new(dict: &Rc<Dict>) -> Lab {
        Lab { typer: Typer::new(dict), log: Vec::new() }
    }
    pub fn press(&mut self, key: Key) {
        for ev in self.typer.press(key, None) {
            let line = match ev {
                Ev::Expand { trigger, auto, text } => {
                    let shown: String = parse_template(&text).0.into_iter().collect();
                    format!("{} `{}` → {}", if auto { "自動で化けた" } else { "Tab で展開" }, trigger, shown.replace('\n', " ").trim())
                }
                Ev::Fraction(s) => format!("自動分数 → {s}"),
                Ev::Undo => "展開を元に戻した".to_string(),
                _ => continue,
            };
            self.log.push(line);
        }
    }
}
