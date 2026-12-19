// 窓を開かずに確かめる: ./run.sh --selftest
//   1. 見本の HTML に annotate.js が差し込まれるか
//   2. claude -p が答えを流してくるか(短い質問を1回だけ)
use crate::{claude, page};

pub fn run() -> i32 {
    let sample = std::env::current_dir().unwrap().join("arist_tensr_geo.html");
    let html = std::fs::read_to_string(&sample).unwrap_or_default();
    let out = page::inject(&html);
    let ok1 = out.contains("data-yohaku") && out.len() > html.len();
    println!("[1] 差し込み: {} ({} → {} 字)", if ok1 { "OK" } else { "NG" }, html.len(), out.len());

    let a = claude::Ask {
        page: sample.to_string_lossy().into_owned(),
        prompt: format!("{} の <title> の中身だけを答えて", sample.display()),
        system: "短く答える。".into(),
        model: "sonnet".into(),
        session: None,
    };
    let mut text = String::new();
    let mut ok2 = false;
    claude::run(&a, |_| {}, |kind, data| match kind {
        "delta" => text.push_str(data.as_str().unwrap_or("")),
        "tool" | "session" => println!("    {kind}: {data}"),
        "done" => ok2 = true,
        _ => println!("    {kind}: {data}"),
    });
    println!("[2] claude: {} 「{}」", if ok2 { "OK" } else { "NG" }, text.trim());
    if ok1 && ok2 { 0 } else { 1 }
}
