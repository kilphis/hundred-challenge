//! 打鍵の台本(お手本・--sim 用)。普通の文字はそのまま1打、特殊キーは <Tab> <Left> <Right> <Bs> <Undo> <Home> <End> <Sp> <Lt>。
use crate::editor::Key;

pub fn parse(s: &str) -> Vec<Key> {
    let cs: Vec<char> = s.chars().collect();
    let mut out = Vec::new();
    let mut i = 0;
    while i < cs.len() {
        if cs[i] == '<' {
            if let Some(j) = cs[i..].iter().position(|&c| c == '>') {
                let name: String = cs[i + 1..i + j].iter().collect();
                let k = match name.as_str() {
                    "Tab" => Some(Key::Tab),
                    "Left" => Some(Key::Left),
                    "Right" => Some(Key::Right),
                    "Bs" => Some(Key::Back),
                    "Undo" => Some(Key::Undo),
                    "Home" => Some(Key::Home),
                    "End" => Some(Key::End),
                    "Sp" => Some(Key::Char(' ')),
                    "Lt" => Some(Key::Char('<')),
                    _ => None,
                };
                if let Some(k) = k {
                    out.push(k);
                    i += j + 1;
                    continue;
                }
            }
        }
        out.push(Key::Char(cs[i]));
        i += 1;
    }
    out
}

/// 打鍵を台本どおりに流して、最後の文字列と、誘爆(展開の結果がお題から外れた回数)を返す。
pub fn run(dict: &std::rc::Rc<crate::dict::Dict>, keys: &str) -> crate::editor::Editor {
    let mut ed = crate::editor::Editor::new(dict.clone());
    for k in parse(keys) {
        ed.press(k);
    }
    ed
}
