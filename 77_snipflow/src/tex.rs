//! 数式(LaTeX の一部)を読んで木にする。描画は texview.rs。読めないマクロは Bad で残して、赤く見せる。
use crate::symbols::{big_op, combining, is_fn, symbol};

#[derive(Clone, Debug)]
pub enum Node {
    Var(String),
    Num(String),
    Ch(String),
    Text(String),
    Op(String),
    Big(String, bool),
    Row(Vec<Node>),
    Frac(Box<Node>, Box<Node>),
    Sqrt(Option<Box<Node>>, Box<Node>),
    Script { base: Box<Node>, sup: Option<Box<Node>>, sub: Option<Box<Node>> },
    Accent(Box<Node>, String),
    Bar(Box<Node>, bool),
    Bold(Box<Node>),
    Bb(String),
    Cal(String),
    Delim(String, Box<Node>, String),
    Matrix(Vec<Vec<Node>>, &'static str, &'static str),
    Space(f32),
    Bad(String),
}

struct P {
    cs: Vec<char>,
    i: usize,
}

pub fn parse(src: &str) -> Node {
    let mut p = P { cs: src.chars().collect(), i: 0 };
    let mut all = Vec::new();
    while p.i < p.cs.len() {
        all.push(p.row());
        if p.i < p.cs.len() {
            p.i += 1; // 余った `}` `&` などは読み捨てる
        }
    }
    Node::Row(all)
}

impl P {
    fn peek(&self) -> Option<char> {
        self.cs.get(self.i).copied()
    }
    fn skip_ws(&mut self) {
        while self.peek().is_some_and(|c| c.is_whitespace()) {
            self.i += 1;
        }
    }
    fn at_cmd(&self, name: &str) -> bool {
        self.cs[self.i.min(self.cs.len())..].iter().take(name.len()).collect::<String>() == name
    }

    /// `}` `&` `\\` `\right` `\end` か終わりまでを1行として読む。
    fn row(&mut self) -> Node {
        let mut out = Vec::new();
        loop {
            self.skip_ws();
            match self.peek() {
                None | Some('}') | Some('&') => break,
                Some('\\') if self.cs.get(self.i + 1) == Some(&'\\') || self.at_cmd("\\right") || self.at_cmd("\\end") => break,
                _ => {}
            }
            let base = self.atom();
            out.push(self.scripts(base));
        }
        Node::Row(out)
    }

    fn scripts(&mut self, base: Node) -> Node {
        let (mut sup, mut sub) = (None, None);
        loop {
            self.skip_ws();
            match self.peek() {
                Some('^') if sup.is_none() => {
                    self.i += 1;
                    sup = Some(Box::new(self.atom()));
                }
                Some('_') if sub.is_none() => {
                    self.i += 1;
                    sub = Some(Box::new(self.atom()));
                }
                _ => break,
            }
        }
        if sup.is_none() && sub.is_none() {
            base
        } else {
            Node::Script { base: Box::new(base), sup, sub }
        }
    }

    fn group_raw(&mut self) -> String {
        self.skip_ws();
        if self.peek() != Some('{') {
            return self.peek().map(|c| { self.i += 1; c.to_string() }).unwrap_or_default();
        }
        self.i += 1;
        let (mut depth, mut s) = (1, String::new());
        while let Some(c) = self.peek() {
            self.i += 1;
            match c {
                '{' => depth += 1,
                '}' => {
                    depth -= 1;
                    if depth == 0 {
                        break;
                    }
                }
                _ => {}
            }
            s.push(c);
        }
        s
    }

    fn atom(&mut self) -> Node {
        self.skip_ws();
        let Some(c) = self.peek() else { return Node::Row(vec![]) };
        self.i += 1;
        match c {
            '{' => {
                let r = self.row();
                if self.peek() == Some('}') {
                    self.i += 1;
                }
                r
            }
            '\\' => self.command(),
            c if c.is_ascii_alphabetic() => Node::Var(c.to_string()),
            c if c.is_ascii_digit() => {
                let mut s = c.to_string();
                while self.peek().is_some_and(|d| d.is_ascii_digit() || d == '.') {
                    s.push(self.peek().unwrap());
                    self.i += 1;
                }
                Node::Num(s)
            }
            '-' => Node::Ch("−".into()),
            '*' => Node::Ch("∗".into()),
            '\'' => Node::Ch("′".into()),
            '^' | '_' => {
                self.i -= 1;
                Node::Row(vec![]) // 土台が無い添字
            }
            c => Node::Ch(c.to_string()),
        }
    }

    fn delim(&mut self) -> String {
        self.skip_ws();
        match self.peek() {
            Some('\\') => {
                self.i += 1;
                let n = self.name();
                symbol(&n).map(String::from).unwrap_or(n)
            }
            Some('.') => {
                self.i += 1;
                String::new()
            }
            Some(c) => {
                self.i += 1;
                c.to_string()
            }
            None => String::new(),
        }
    }

    fn name(&mut self) -> String {
        let mut n = String::new();
        if self.peek().is_some_and(|c| c.is_ascii_alphabetic()) {
            while self.peek().is_some_and(|c| c.is_ascii_alphabetic()) {
                n.push(self.peek().unwrap());
                self.i += 1;
            }
        } else if let Some(c) = self.peek() {
            n.push(c);
            self.i += 1;
        }
        n
    }

    fn command(&mut self) -> Node {
        let n = self.name();
        match n.as_str() {
            "frac" | "dfrac" | "tfrac" => Node::Frac(Box::new(self.atom()), Box::new(self.atom())),
            "sqrt" => {
                self.skip_ws();
                let idx = if self.peek() == Some('[') {
                    let mut s = String::new();
                    self.i += 1;
                    while let Some(c) = self.peek() {
                        self.i += 1;
                        if c == ']' {
                            break;
                        }
                        s.push(c);
                    }
                    Some(Box::new(parse(&s)))
                } else {
                    None
                };
                Node::Sqrt(idx, Box::new(self.atom()))
            }
            "text" | "mathrm" | "operatorname" | "pu" | "ce" | "textrm" => Node::Text(self.group_raw()),
            "mathbf" | "boldsymbol" | "bm" => Node::Bold(Box::new(self.atom())),
            "mathbb" => Node::Bb(self.group_raw()),
            "mathcal" | "mathscr" => Node::Cal(self.group_raw()),
            "overline" | "bar" => Node::Bar(Box::new(self.atom()), true),
            "underline" => Node::Bar(Box::new(self.atom()), false),
            "left" => {
                let l = self.delim();
                let inner = self.row();
                let r = if self.at_cmd("\\right") {
                    self.i += 6;
                    self.delim()
                } else {
                    String::new()
                };
                Node::Delim(l, Box::new(inner), r)
            }
            "bra" => Node::Delim("⟨".into(), Box::new(self.atom()), "|".into()),
            "ket" => Node::Delim("|".into(), Box::new(self.atom()), "⟩".into()),
            "braket" => Node::Delim("⟨".into(), Box::new(self.atom()), "⟩".into()),
            "pmod" => Node::Delim("(".into(), Box::new(Node::Row(vec![Node::Op("mod".into()), self.atom()])), ")".into()),
            "begin" => self.env(),
            "," | ";" | ":" | "!" | " " => Node::Space(0.2),
            "quad" => Node::Space(1.0),
            "qquad" => Node::Space(2.0),
            "\\" => Node::Space(0.5),
            "limits" | "nolimits" | "displaystyle" | "textstyle" | "cancel" | "underbrace" | "overbrace" => Node::Row(vec![]),
            _ => {
                if let Some(c) = combining(&n) {
                    return Node::Accent(Box::new(self.atom()), c.to_string());
                }
                if let Some((g, limits)) = big_op(&n) {
                    return Node::Big(g.into(), limits);
                }
                if is_fn(&n) {
                    return Node::Op(n);
                }
                match symbol(&n) {
                    Some(s) => Node::Ch(s.into()),
                    None => Node::Bad(format!("\\{n}")),
                }
            }
        }
    }

    fn env(&mut self) -> Node {
        let name = self.group_raw();
        let (l, r) = match name.as_str() {
            "pmatrix" => ("(", ")"),
            "bmatrix" => ("[", "]"),
            "Bmatrix" => ("{", "}"),
            "vmatrix" => ("|", "|"),
            "Vmatrix" => ("‖", "‖"),
            "cases" => ("{", ""),
            _ => ("", ""),
        };
        let mut rows = vec![vec![]];
        loop {
            let cell = self.row();
            rows.last_mut().unwrap().push(cell);
            match self.peek() {
                Some('&') => self.i += 1,
                Some('\\') if self.cs.get(self.i + 1) == Some(&'\\') => {
                    self.i += 2;
                    rows.push(vec![]);
                }
                Some('\\') if self.at_cmd("\\end") => {
                    self.i += 4;
                    self.group_raw();
                    break;
                }
                _ => break,
            }
        }
        if rows.last().is_some_and(|r| r.iter().all(|c| matches!(c, Node::Row(v) if v.is_empty()))) && rows.len() > 1 {
            rows.pop();
        }
        Node::Matrix(rows, l, r)
    }
}
