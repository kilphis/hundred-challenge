//! 起動引数の読み取り(窓なし)。ユーザーが打つ `cargo run src/main.rs --a` の形も通ること。
use snipflow::app::Start;
use snipflow::cli::parse_start;

fn p(a: &[&str]) -> Result<Start, String> {
    parse_start(&a.iter().map(|s| s.to_string()).collect::<Vec<_>>())
}

#[test]
fn accepts_the_form_the_user_types() {
    assert_eq!(p(&["src/main.rs", "--a"]), Ok(Start::A(0)));
    assert_eq!(p(&["src/main.rs", "--b"]), Ok(Start::B));
    assert_eq!(p(&["src/main.rs", "--c"]), Ok(Start::C));
    assert_eq!(p(&["src/main.rs", "--", "c"]), Ok(Start::C));
    assert_eq!(p(&["src/main.rs"]), Ok(Start::Menu));
}

#[test]
fn accepts_other_forms() {
    assert_eq!(p(&[]), Ok(Start::Menu));
    assert_eq!(p(&["a"]), Ok(Start::A(0)));
    assert_eq!(p(&["a", "2"]), Ok(Start::A(1)));
    assert_eq!(p(&["--a", "3"]), Ok(Start::A(2)));
    assert_eq!(p(&["--ver", "b"]), Ok(Start::B));
    assert_eq!(p(&["-v", "c"]), Ok(Start::C));
    assert_eq!(p(&["--mode", "rhythm"]), Ok(Start::C));
}

#[test]
fn rejects_nonsense() {
    assert!(p(&["zzz"]).is_err());
    assert!(p(&["--ver"]).is_err());
    assert!(p(&["a", "b", "c"]).is_err());
}
