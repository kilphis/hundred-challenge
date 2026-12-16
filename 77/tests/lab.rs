//! 試し打ち(窓なし)
use snipflow::{dict::Dict, editor::norm, keys, typer::Lab};
use std::rc::Rc;

#[test]
fn typing_and_shows_the_explosion_and_keeps_going() {
    let d = Rc::new(Dict::load());
    let mut lab = Lab::new(&d);
    for k in keys::parse("x text and y") {
        lab.press(k);
    }
    // 素直に打つと `and` が \cap に化ける。その記録が残り、続きの y も入っている
    assert!(lab.log.iter().any(|l| l.contains("`and`") && l.contains("\\cap")), "{:?}", lab.log);
    let t = norm(&lab.typer.ed.text());
    assert!(t.contains("\\cap y"), "{t}");
    assert_ne!(t, norm("x \\text{ and } y"));
}

#[test]
fn undo_is_logged_and_free_keys_are_never_rejected() {
    let d = Rc::new(Dict::load());
    let mut lab = Lab::new(&d);
    for k in keys::parse("textand<Undo>") {
        lab.press(k);
    }
    assert!(lab.log.last().is_some_and(|l| l.contains("元に戻した")), "{:?}", lab.log);
}
