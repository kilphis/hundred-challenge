//! お題の定義(中身)。調整で変わるものはここだけ。
//! ページ埋め/リズム: お題の式は「お手本の打鍵(keys)をエンジンに流した結果」。だから必ず打てる。
//! 誘爆よけ: お題の式(target)・素直に打つと化ける打ち方(greedy)・避ける打ち方(dodge)。
use crate::dict::Dict;
use crate::editor::norm;
use crate::hint::{explain, Step};
use crate::keys;
use std::rc::Rc;

pub struct Page {
    pub title: &'static str,
    pub lines: &'static [&'static str],
}

pub const PAGES: [Page; 3] = [
    Page {
        title: "微積分",
        lines: &[
            "dy/dx",
            "dint<Tab><Tab>xsr<Tab><Tab>",
            "lim<Tab><Tab>1/n",
            "sum<Tab><Tab><Tab><Tab>isr",
            "par<Tab>f<Tab><Tab>",
            "ee-xsr",
            "sqxsr+1<Tab>",
            "sinsr x+cossr x=1",
        ],
    },
    Page {
        title: "代数・集合",
        lines: &[
            "RRrdn",
            "A sub= B",
            "x inn RR",
            "forall x inn X",
            "A and B = eset",
            "vvec = (v1,v2)",
            "det A != 0",
            "pmata & b \\\\ c & d",
        ],
    },
    Page {
        title: "物理・確率",
        lines: &[
            "E=mcsr",
            "Gm1m2/rsr",
            "ddt x = v",
            "P(A and B)",
            "A ox B",
            "brkpsi<Tab>phi",
            "infiee-xsr<Tab><Tab><Tab>",
            "@ssr = 1/N<Tab> sum<Tab><Tab><Tab><Tab>(xii - mu)sr",
        ],
    },
];

pub struct Trap {
    pub target: &'static str,
    pub greedy: &'static str,
    pub dodge: &'static str,
    pub why: &'static str,
}

pub const TRAPS: [Trap; 10] = [
    Trap { target: "\\text{and}", greedy: "textand", dodge: "textad<Left>n", why: "`and` は単語の頭で \\cap に化ける(w オプション)" },
    Trap { target: "\\text{dot}", greedy: "textdot", dodge: "textdt<Left>o", why: "`dot` が \\dot{} になる" },
    Trap { target: "\\text{vector}", greedy: "textvector", dodge: "textvctor<Left><Left><Left><Left>e", why: "`vec` が \\vec{} になる" },
    Trap { target: "\\text{inner}", greedy: "textinner", dodge: "textiner<Left><Left><Left>n", why: "`inn` が \\in になる" },
    Trap { target: "\\text{alpha}", greedy: "textalpha", dodge: "textalpa<Left>h", why: "ギリシャ文字の名前は、打った瞬間に \\alpha に化ける" },
    Trap { target: "\\text{the set}", greedy: "textthe set", dodge: "textthe st<Left>e", why: "`set` が \\{ \\} になる(単語の頭だけ)" },
    Trap { target: "\\hbar", greedy: "hbar", dodge: "\\hbr<Left>a", why: "`hbar` の `bar` が先に \\bar{h} にしてしまう" },
    Trap { target: "\\operatorname{sinc} x", greedy: "\\operatorname{sinc} x", dodge: "\\operatorname{snc<Left><Left>i<End> x", why: "`sin` が \\sin になって `c` が余る" },
    Trap { target: "x \\text{ and } y", greedy: "x text and y", dodge: "x text ad <Left><Left>n<End> y", why: "文章の中の `and` が \\cap になる" },
    Trap { target: "\\text{mod}", greedy: "textmod", dodge: "textmd<Left>o", why: "`mod` が |  | になる" },
];

/// お題1行ぶん(ページ埋め・リズム)
#[derive(Clone)]
pub struct Item {
    pub target: String,
    pub model: &'static str,
    pub model_keys: usize,
    /// お手本の分解(打っている最中に見せる)
    pub steps: Vec<Step>,
}

pub fn make_items(dict: &Rc<Dict>, lines: &[&'static str]) -> Vec<Item> {
    lines
        .iter()
        .map(|k| Item { target: keys::run(dict, k).text(), model: k, model_keys: keys::parse(k).len(), steps: explain(dict, k) })
        .collect()
}

pub fn all_items(dict: &Rc<Dict>) -> Vec<Item> {
    PAGES.iter().flat_map(|p| make_items(dict, p.lines)).collect()
}

/// 全部のお題が成り立つかを確かめて、1行ずつ報告する(--check)。問題の数を返す。
pub fn check(dict: &Rc<Dict>) -> usize {
    let mut bad = 0;
    for p in &PAGES {
        println!("== {}", p.title);
        for it in make_items(dict, p.lines) {
            let ok = !it.target.contains("\\\\") || it.target.contains("pmatrix");
            println!("  {:>2}打  {:<46} <- {}", it.model_keys, it.target.trim(), it.model);
            if !ok {
                bad += 1;
            }
        }
    }
    println!("== 誘爆よけ");
    for t in &TRAPS {
        let g = keys::run(dict, t.greedy).text();
        let d = keys::run(dict, t.dodge).text();
        let dodge_ok = norm(&d) == norm(t.target);
        let trap_ok = norm(&g) != norm(t.target);
        println!("  {:<24} 素直→{:<28} 避ける→{:<24} {}", t.target, g, d, if dodge_ok && trap_ok { "OK" } else { "NG" });
        if !(dodge_ok && trap_ok) {
            bad += 1;
        }
    }
    bad
}
