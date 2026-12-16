//! タイピングの核(窓なし): キー列を1打ずつ判定する。合っていれば進み、違えばミスで進まない。
use snipflow::defs::{PAGES, TRAPS};
use snipflow::dict::Dict;
use snipflow::editor::{norm, Editor, Key};
use snipflow::guide::{rank, Guide, Hit, Score};
use std::rc::Rc;

#[test]
fn right_keys_advance_and_finish() {
    let mut g = Guide::new("dy/dx");
    let hits: Vec<Hit> = "dy/dx".chars().map(|c| g.press(Key::Char(c))).collect();
    assert_eq!(hits, vec![Hit::Ok, Hit::Ok, Hit::Ok, Hit::Ok, Hit::Done]);
    assert!(g.done());
}

#[test]
fn a_wrong_key_is_a_miss_and_does_not_advance() {
    let mut g = Guide::new("ab<Tab>");
    assert_eq!(g.press(Key::Char('a')), Hit::Ok);
    assert_eq!(g.press(Key::Char('x')), Hit::Miss);
    assert_eq!(g.pos, 1);
    assert_eq!(g.wrong, Some(Key::Char('x')));
    assert_eq!(g.press(Key::Char('b')), Hit::Ok);
    assert_eq!(g.wrong, None); // 正しく打てば赤が消える
    assert_eq!(g.press(Key::Tab), Hit::Done);
}

#[test]
fn score_counts_accuracy_speed_and_combo() {
    let mut s = Score::default();
    for _ in 0..9 {
        s.hit();
    }
    s.miss();
    assert_eq!(s.combo, 0);
    assert_eq!(s.best, 9);
    assert!((s.accuracy() - 90.0).abs() < 0.01);
    assert!((s.kpm(6.0) - 90.0).abs() < 0.01); // 9打を6秒 = 毎分90打
    assert_eq!(rank(99.0, 250.0), "S");
    assert_eq!(rank(99.0, 100.0), "B"); // 正確でも遅ければ上がらない
    assert_eq!(rank(80.0, 300.0), "C"); // 速くても荒ければ上がらない
}

/// 画面に出す「打つキー」をそのまま打てば、必ずお題の式になる(ページ・誘爆よけの全行)。
#[test]
fn typing_the_shown_keys_always_builds_the_target() {
    let dict = Rc::new(Dict::load());
    let scripts: Vec<&str> = PAGES.iter().flat_map(|p| p.lines.iter().copied()).chain(TRAPS.iter().map(|t| t.dodge)).collect();
    for sc in scripts {
        let mut g = Guide::new(sc);
        let mut ed = Editor::new(dict.clone());
        while let Some(k) = g.next() {
            ed.press(k);
            g.press(k);
        }
        assert!(g.done(), "{sc}");
        assert!(!ed.text().trim().is_empty(), "{sc}");
    }
    for t in &TRAPS {
        let mut ed = Editor::new(dict.clone());
        for k in snipflow::keys::parse(t.dodge) {
            ed.press(k);
        }
        assert_eq!(norm(&ed.text()), norm(t.target), "{}", t.dodge);
    }
}
