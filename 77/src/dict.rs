//! Latex Suite 互換の辞書(data/snippets.json)の読み込みと、打った文字列との照合。
//! 数式の中だけで動く前提(t/T/v/M のスニペットは使わない。n=インライン数式は使う)。
use fancy_regex::Regex;
use serde::Deserialize;
use std::collections::{BTreeMap, HashMap};
use std::sync::OnceLock;

const RAW: &str = include_str!("../data/snippets.json");

#[derive(Deserialize)]
struct File {
    variables: HashMap<String, String>,
    snippets: Vec<Raw>,
}
#[derive(Deserialize)]
struct Raw {
    trigger: String,
    regex: bool,
    replacement: String,
    options: String,
    #[serde(default)]
    priority: i32,
}

pub struct Snippet {
    pub trigger: String,
    re: Option<Regex>,
    pub replacement: String,
    pub auto: bool,
    word: bool,
    pub priority: i32,
}

/// 照合の結果。start/len は buf の文字位置。text は `$0` などを含む展開テンプレート。
pub struct Hit {
    pub start: usize,
    pub len: usize,
    pub text: String,
    pub trigger: String,
    pub auto: bool,
}

pub struct Dict {
    snippets: Vec<Snippet>,
    pub dropped: Vec<String>,
}

fn usable(opts: &str) -> bool {
    !opts.contains(['t', 'T', 'v', 'M']) && (opts.contains('m') || opts.contains('n'))
}

impl Dict {
    pub fn load() -> Dict {
        let f: File = serde_json::from_str(RAW).expect("snippets.json");
        let mut snippets = Vec::new();
        let mut dropped = Vec::new();
        for r in f.snippets {
            if !usable(&r.options) {
                continue;
            }
            let mut trig = r.trigger.clone();
            for (k, v) in &f.variables {
                trig = trig.replace(k, v);
            }
            let re = if r.regex || r.options.contains('r') {
                match Regex::new(&format!("(?:{trig})$")) {
                    Ok(re) => Some(re),
                    Err(_) => {
                        dropped.push(trig);
                        continue;
                    }
                }
            } else {
                None
            };
            snippets.push(Snippet {
                trigger: trig,
                re,
                replacement: r.replacement,
                auto: r.options.contains('A'),
                word: r.options.contains('w'),
                priority: r.priority,
            });
        }
        Dict { snippets, dropped }
    }

    pub fn len(&self) -> usize {
        self.snippets.len()
    }

    /// `before`(カーソルの手前の文字列)の末尾に合うスニペットを1つ選ぶ。
    /// 優先度が高いもの → 一致が長いもの → 辞書で先のもの。
    pub fn find(&self, before: &str, auto_only: bool) -> Option<Hit> {
        // Latex Suite は数式の直前に `$` があるので、行頭にも「非単語文字が1つある」ことにして照合する
        let hay = format!(" {before}");
        let mut best: Option<((i32, usize), Hit)> = None;
        for s in &self.snippets {
            if auto_only && !s.auto {
                continue;
            }
            let (start_b, groups) = match &s.re {
                None => {
                    if !hay.ends_with(&s.trigger) || hay.len() - s.trigger.len() == 0 {
                        continue;
                    }
                    (hay.len() - s.trigger.len(), Vec::new())
                }
                Some(re) => match re.captures(&hay) {
                    Ok(Some(c)) => {
                        let m = c.get(0).unwrap();
                        let g = (1..c.len())
                            .map(|i| c.get(i).map_or(String::new(), |x| x.as_str().to_string()))
                            .collect();
                        (m.start(), g)
                    }
                    _ => continue,
                },
            };
            if s.word && hay[..start_b].chars().last().is_some_and(|c| c.is_alphanumeric() || c == '_') {
                continue;
            }
            let mut text = fill_groups(&s.replacement, &groups);
            let (start, len) = if start_b == 0 {
                // 照合用の空白を巻き込んだ場合は、その分を捨てる
                if let Some(t) = text.strip_prefix(' ') {
                    text = t.to_string();
                }
                (0, hay.chars().count() - 1)
            } else {
                (hay[..start_b].chars().count() - 1, hay[start_b..].chars().count())
            };
            if len == 0 {
                continue;
            }
            let key = (s.priority, len);
            if best.as_ref().is_none_or(|(k, _)| key > *k) {
                best = Some((key, Hit { start, len, text, trigger: s.trigger.clone(), auto: s.auto }));
            }
        }
        best.map(|(_, h)| h)
    }

    /// 自動展開(A)。辞書に合うものが無ければ、独自実装の「文字+数字 → 添字」を試す。
    pub fn find_auto(&self, before: &str) -> Option<Hit> {
        self.find(before, true).or_else(|| native_subscript(before))
    }
}

/// `[[n]]` を正規表現のn番目のグループ(n+1番)で置き換える。
fn fill_groups(rep: &str, groups: &[String]) -> String {
    let mut out = String::new();
    let cs: Vec<char> = rep.chars().collect();
    let mut i = 0;
    while i < cs.len() {
        if cs[i] == '[' && cs.get(i + 1) == Some(&'[') {
            if let Some(d) = cs.get(i + 2).and_then(|c| c.to_digit(10)) {
                if cs.get(i + 3) == Some(&']') && cs.get(i + 4) == Some(&']') {
                    out.push_str(groups.get(d as usize).map_or("", |s| s.as_str()));
                    i += 5;
                    continue;
                }
            }
        }
        out.push(cs[i]);
        i += 1;
    }
    out
}

/// 関数で書かれていて抽出できなかった「x2 → x_{2}」を独自に実装したもの(挙動は推定)。
/// ギリシャ文字: `\alpha2` → `\alpha_{2}`、その他のマクロ: `\sin2` → `\sin 2`、1文字: `x2` → `x_{2}`。
fn native_subscript(before: &str) -> Option<Hit> {
    static RE: OnceLock<Regex> = OnceLock::new();
    let re = RE.get_or_init(|| {
        Regex::new(r"(?:(\\(?:alpha|beta|gamma|delta|epsilon|varepsilon|zeta|eta|theta|vartheta|iota|kappa|lambda|mu|nu|xi|pi|rho|sigma|tau|phi|varphi|chi|psi|omega|Gamma|Delta|Theta|Lambda|Sigma|Phi|Psi|Omega))|(\\[A-Za-z]+)|([A-Za-z]))(\d)$").unwrap()
    });
    let c = re.captures(before).ok()??;
    let m = c.get(0)?;
    let digit = c.get(4)?.as_str();
    let text = if let Some(g) = c.get(1) {
        format!("{}_{{{digit}}}", g.as_str())
    } else if let Some(g) = c.get(2) {
        format!("{} {digit}", g.as_str())
    } else {
        format!("{}_{{{digit}}}", c.get(3)?.as_str())
    };
    Some(Hit {
        start: before[..m.start()].chars().count(),
        len: m.as_str().chars().count(),
        text,
        trigger: "x2→x_{2}".into(),
        auto: true,
    })
}

/// 展開テンプレートの中の停止位置(タブストップ)。ranges の先頭が主、残りは同じ番号のミラー。
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Stop {
    pub idx: u32,
    pub ranges: Vec<(usize, usize)>,
}

/// `$0` `$1` `${0:既定}` `${VISUAL}` を読んで、本文と停止位置(番号の昇順)に分ける。
pub fn parse_template(t: &str) -> (Vec<char>, Vec<Stop>) {
    let cs: Vec<char> = t.chars().collect();
    let mut out: Vec<char> = Vec::new();
    let mut stops: BTreeMap<u32, Vec<(usize, usize)>> = BTreeMap::new();
    let mut i = 0;
    while i < cs.len() {
        if cs[i] == '$' && i + 1 < cs.len() {
            if cs[i + 1].is_ascii_digit() {
                let mut j = i + 1;
                let mut n = 0u32;
                while j < cs.len() && cs[j].is_ascii_digit() {
                    n = n * 10 + cs[j].to_digit(10).unwrap();
                    j += 1;
                }
                stops.entry(n).or_default().push((out.len(), out.len()));
                i = j;
                continue;
            }
            if cs[i + 1] == '{' {
                let mut depth = 1;
                let mut j = i + 2;
                while j < cs.len() && depth > 0 {
                    match cs[j] {
                        '{' => depth += 1,
                        '}' => depth -= 1,
                        _ => {}
                    }
                    j += 1;
                }
                let inner: String = cs[i + 2..j.saturating_sub(1)].iter().collect();
                if let Some((num, def)) = inner.split_once(':') {
                    if let Ok(n) = num.parse::<u32>() {
                        let d: Vec<char> = def.chars().collect();
                        stops.entry(n).or_default().push((out.len(), out.len() + d.len()));
                        out.extend(d);
                    }
                }
                i = j;
                continue;
            }
        }
        out.push(cs[i]);
        i += 1;
    }
    (out, stops.into_iter().map(|(idx, ranges)| Stop { idx, ranges }).collect())
}
