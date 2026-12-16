//! お手本の分解(窓なし)
use snipflow::{dict::Dict, hint::explain};
use std::rc::Rc;

fn d() -> Rc<Dict> {
    Rc::new(Dict::load())
}

#[test]
fn fraction_is_one_step_then_the_rest() {
    let s = explain(&d(), "dy/dx");
    assert_eq!(s.len(), 2);
    assert_eq!(s[0].keys, "d y /");
    assert_eq!(s[0].label, "自動分数");
    assert!(s[0].out.contains("\\frac{dy}"));
    assert_eq!(s[1].label, "そのまま打つ");
}

#[test]
fn consecutive_tabs_are_merged() {
    let s = explain(&d(), "dint<Tab><Tab>xsr<Tab><Tab>");
    assert_eq!(s[0].keys, "d i n t");
    assert!(s[0].out.contains("\\int_{0}^{1}"), "{:?}", s[0].out);
    assert_eq!(s[1].keys, "TAB TAB");
    assert_eq!(s[1].label, "次の穴へ");
}

#[test]
fn every_page_line_and_trap_explains_without_panicking() {
    let dict = d();
    for p in &snipflow::defs::PAGES {
        for l in p.lines {
            assert!(!explain(&dict, l).is_empty(), "{l}");
        }
    }
    for t in &snipflow::defs::TRAPS {
        assert!(!explain(&dict, t.dodge).is_empty(), "{}", t.dodge);
    }
}
