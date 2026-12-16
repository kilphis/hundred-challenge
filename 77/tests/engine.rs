//! エンジンとお題の確認(窓なし)。cargo test
use snipflow::{defs, dict::Dict, keys};
use std::rc::Rc;

fn run(k: &str) -> String {
    keys::run(&Rc::new(Dict::load()), k).text()
}

#[test]
fn dictionary_loads_everything() {
    let d = Dict::load();
    assert_eq!(d.dropped.len(), 0, "読めずに落ちた正規表現: {:?}", d.dropped);
    assert!(d.len() > 150);
}

#[test]
fn auto_subscript_and_greek() {
    assert_eq!(run("x2"), "x_{2}");
    assert_eq!(run("@a2"), "\\alpha_{2}");
    assert_eq!(run("xii"), "x_{i}"); // xi が \xi に化けた直後の i を規則 \xii が拾う
    assert_eq!(run("sin2"), "\\sin 2");
}

#[test]
fn auto_fraction_and_nesting() {
    assert_eq!(run("a/b"), "\\frac{a}{b}");
    assert_eq!(run("(a+b)/2"), "\\frac{a+b}{2}");
    assert_eq!(run("//ab<Tab>cd<Tab>"), "\\frac{ab}{cd}");
}

#[test]
fn tabstops_with_mirrors_and_defaults() {
    assert_eq!(run("dint0<Tab>1<Tab>x^2<Tab>x<Tab>"), "\\int_{0}^{1} x^2 \\, dx ");
    assert_eq!(run("beg"), "\\begin{}  \\end{}");
}

#[test]
fn undo_returns_to_typed_trigger() {
    assert_eq!(run("dx<Undo>"), "d");
    assert_eq!(run("inn<Undo>"), "inn"); // 展開だけ取り消して、打った文字は残る
}

#[test]
fn closing_bracket_is_skipped() {
    assert_eq!(run("(x)"), "(x)");
    assert_eq!(run("x^{2}"), "x^{2}");
}

#[test]
fn every_defined_item_holds() {
    assert_eq!(defs::check(&Rc::new(Dict::load())), 0);
}
