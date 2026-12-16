//! 打鍵を受けて文字列を組み立てるエディタ(Latex Suite 風)。窓には依存しない。
//! 自動展開(A)・Tab 展開・タブストップ(`$0 $1`、同じ番号はミラー)・自動括弧・自動分数・Ctrl+Z。
use crate::dict::{parse_template, Dict, Stop};
use std::rc::Rc;

#[derive(Clone, Default)]
pub struct State {
    pub buf: Vec<char>,
    pub cur: usize,
    /// いま打ち込み中の停止位置(同じ番号のミラーは同時に打たれる)
    pub active: Option<Stop>,
    pub pending: Vec<Stop>,
    /// 最後の Tab で出る場所(展開の終わり)
    pub exit: Option<usize>,
    /// active の主範囲(既定テキスト)が選択されている
    pub sel: bool,
}

#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Key {
    Char(char),
    Tab,
    Back,
    Left,
    Right,
    Home,
    End,
    Undo,
}

#[derive(Clone, PartialEq, Debug)]
pub enum Ev {
    Expand { trigger: String, auto: bool, text: String },
    Fraction(String),
    Jump,
    Skip,
    Undo,
}

fn shift(x: &mut usize, at: usize, del: usize, d: isize) {
    if *x >= at + del {
        *x = (*x as isize + d) as usize;
    } else if *x > at {
        *x = at;
    }
}

impl State {
    /// buf の at から del 文字を ins に置き換え、停止位置・出口の位置を直す。
    fn splice(&mut self, at: usize, del: usize, ins: &[char]) {
        self.buf.splice(at..at + del, ins.iter().copied());
        let d = ins.len() as isize - del as isize;
        let stops = self.active.iter_mut().chain(self.pending.iter_mut());
        for s in stops {
            for r in &mut s.ranges {
                shift(&mut r.0, at, del, d);
                shift(&mut r.1, at, del, d);
            }
        }
        if let Some(e) = &mut self.exit {
            shift(e, at, del, d);
        }
    }

    fn activate(&mut self, s: Stop) {
        let (a, b) = s.ranges[0];
        self.cur = b;
        self.sel = a < b;
        if self.pending.is_empty() && a == b && self.exit == Some(a) {
            self.exit = None; // 最後の停止位置が出口と同じ場所なら、ここで展開は終わり
            self.active = None;
        } else {
            self.active = Some(s);
        }
    }

    /// active の全ミラーに同時に打つ(選択中なら中身を置き換える)。
    fn type_active(&mut self, ins: &[char]) {
        let replace = self.sel;
        let mut order: Vec<usize> = (0..self.active.as_ref().unwrap().ranges.len()).collect();
        order.sort_by_key(|&i| std::cmp::Reverse(self.active.as_ref().unwrap().ranges[i].0));
        for i in order {
            let (s, e) = self.active.as_ref().unwrap().ranges[i];
            let new = if replace {
                self.splice(s, e - s, ins);
                (s, s + ins.len())
            } else {
                self.splice(e, 0, ins);
                (s, e + ins.len())
            };
            self.active.as_mut().unwrap().ranges[i] = new;
        }
        self.sel = false;
        self.cur = self.active.as_ref().unwrap().ranges[0].1;
    }

    fn back_active(&mut self) {
        let all = self.sel;
        let mut order: Vec<usize> = (0..self.active.as_ref().unwrap().ranges.len()).collect();
        order.sort_by_key(|&i| std::cmp::Reverse(self.active.as_ref().unwrap().ranges[i].0));
        for i in order {
            let (s, e) = self.active.as_ref().unwrap().ranges[i];
            let (at, n) = if all { (s, e - s) } else if e > s { (e - 1, 1) } else { (e, 0) };
            if n > 0 {
                self.splice(at, n, &[]);
            }
            self.active.as_mut().unwrap().ranges[i] = (s, e - n);
        }
        self.sel = false;
        self.cur = self.active.as_ref().unwrap().ranges[0].1;
    }

    fn in_active(&self) -> bool {
        self.active.as_ref().is_some_and(|a| self.sel || self.cur == a.ranges[0].1)
    }
}

pub struct Editor {
    pub st: State,
    undo: Vec<State>,
    dict: Rc<Dict>,
}

impl Editor {
    pub fn new(dict: Rc<Dict>) -> Editor {
        Editor { st: State::default(), undo: Vec::new(), dict }
    }
    pub fn clear(&mut self) {
        self.st = State::default();
        self.undo.clear();
    }
    pub fn text(&self) -> String {
        self.st.buf.iter().collect()
    }
    /// 停止位置(まだ打ち込む穴・既定テキスト)の中の文字を除いた本文。誘爆の判定に使う。
    pub fn text_outside_stops(&self) -> String {
        let stops: Vec<(usize, usize)> = self.st.active.iter().chain(self.st.pending.iter()).flat_map(|s| s.ranges.iter().copied()).collect();
        self.st.buf.iter().enumerate().filter(|(i, _)| !stops.iter().any(|(a, b)| i >= a && i < b)).map(|(_, c)| *c).collect()
    }
    fn before(&self) -> String {
        self.st.buf[..self.st.cur].iter().collect()
    }
    fn save(&mut self) {
        self.undo.push(self.st.clone());
    }

    fn expand(&mut self, start: usize, len: usize, text: &str) {
        let (chars, mut stops) = parse_template(text);
        self.st.active = None; // 展開の場所に打っていた停止位置は使い終わり
        self.st.splice(start, len, &chars);
        let had_old = !self.st.pending.is_empty() || self.st.exit.is_some();
        for s in &mut stops {
            for r in &mut s.ranges {
                r.0 += start;
                r.1 += start;
            }
        }
        let end = start + chars.len();
        self.st.sel = false;
        if stops.is_empty() {
            self.st.cur = end;
            return;
        }
        if !had_old {
            self.st.exit = Some(end);
        }
        let mut queue = stops;
        queue.append(&mut self.st.pending);
        let first = queue.remove(0);
        self.st.pending = queue;
        self.st.activate(first);
    }

    fn insert(&mut self, c: char) {
        if self.st.in_active() {
            self.st.type_active(&[c]);
        } else {
            self.st.active = None;
            let at = self.st.cur;
            self.st.splice(at, 0, &[c]);
            self.st.cur += 1;
        }
    }

    pub fn press(&mut self, key: Key) -> Vec<Ev> {
        match key {
            Key::Undo => match self.undo.pop() {
                Some(s) => {
                    self.st = s;
                    vec![Ev::Undo]
                }
                None => vec![],
            },
            Key::Char(c) => self.type_char(c),
            Key::Tab => {
                self.save();
                let before = self.before();
                if let Some(h) = self.dict.find(&before, false) {
                    self.expand(h.start, h.len, &h.text);
                    return vec![Ev::Expand { trigger: h.trigger, auto: false, text: h.text }];
                }
                if !self.st.pending.is_empty() {
                    let s = self.st.pending.remove(0);
                    self.st.activate(s);
                    return vec![Ev::Jump];
                }
                if let Some(e) = self.st.exit.take() {
                    self.st.active = None;
                    self.st.sel = false;
                    self.st.cur = e;
                    return vec![Ev::Jump];
                }
                self.undo.pop();
                vec![]
            }
            Key::Back => {
                self.save();
                if self.st.in_active() && (self.st.sel || self.st.active.as_ref().is_some_and(|a| a.ranges[0].1 > a.ranges[0].0)) {
                    self.st.back_active();
                } else if self.st.cur > 0 {
                    self.st.active = None;
                    self.st.sel = false;
                    let at = self.st.cur - 1;
                    self.st.splice(at, 1, &[]);
                    self.st.cur = at;
                } else {
                    self.undo.pop();
                }
                vec![]
            }
            Key::Left | Key::Right | Key::Home | Key::End => {
                let st = &mut self.st;
                st.sel = false;
                st.cur = match key {
                    Key::Left => st.cur.saturating_sub(1),
                    Key::Right => (st.cur + 1).min(st.buf.len()),
                    Key::Home => 0,
                    _ => st.buf.len(),
                };
                if st.active.as_ref().is_some_and(|a| st.cur < a.ranges[0].0 || st.cur > a.ranges[0].1) {
                    st.active = None;
                }
                vec![]
            }
        }
    }

    fn type_char(&mut self, c: char) -> Vec<Ev> {
        self.save();
        let st = &mut self.st;
        if matches!(c, ')' | ']' | '}') && !st.sel && st.cur < st.buf.len() && st.buf[st.cur] == c {
            st.cur += 1; // 自動で閉じた括弧の上から閉じ括弧を打つと、重ねずに越える
            st.active = None;
            return vec![Ev::Skip];
        }
        self.insert(c);
        if c == '/' {
            if let Some(t) = self.autofrac() {
                return vec![Ev::Fraction(t)];
            }
        }
        let before = self.before();
        if let Some(h) = self.dict.find_auto(&before) {
            self.save(); // Ctrl+Z で「打った直後(展開前)」に戻れるように
            self.expand(h.start, h.len, &h.text);
            return vec![Ev::Expand { trigger: h.trigger, auto: true, text: h.text }];
        }
        vec![]
    }

    /// `/` を打った直後に、直前の項を分子にして \frac{分子}{$0}$1 にする。
    fn autofrac(&mut self) -> Option<String> {
        let e = self.st.cur - 1;
        let (start, num) = crate::fraction::numerator(&self.st.buf, e)?;
        let text = format!("\\frac{{{}}}{{$0}}$1", num.iter().collect::<String>());
        self.expand(start, self.st.cur - start, &text);
        Some(text)
    }
}

/// 比べるための正規化。空白を落とす(`\alpha x` のように、マクロ名の直後に英字が続くときの空白だけ残す)。
pub fn norm(s: &str) -> String {
    let cs: Vec<char> = s.chars().collect();
    let mut out = String::new();
    let mut i = 0;
    while i < cs.len() {
        if cs[i].is_whitespace() {
            while i < cs.len() && cs[i].is_whitespace() {
                i += 1;
            }
            let after_macro = {
                let letters: String = out.chars().rev().take_while(|c| c.is_ascii_alphabetic()).collect();
                !letters.is_empty() && out[..out.len() - letters.len()].ends_with('\\')
            };
            if after_macro && i < cs.len() && cs[i].is_ascii_alphabetic() {
                out.push(' ');
            }
        } else {
            out.push(cs[i]);
            i += 1;
        }
    }
    out
}
