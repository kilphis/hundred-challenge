// 余白問答: 任意の HTML を開き、選んだ箇所に疑問を書き込み、手元の claude -p に聞く。
//
// 仕組みの分担
//   page.rs   … page://localhost/<絶対パス> で手元のファイルを配る。HTML には annotate.js を差し込む
//   store.rs  … 疑問を notes/<名前>.json と .md に保存する
//   claude.rs … claude -p を起動し、流れてくる答えを "claude" イベントで画面へ送る
//   ui/       … 画面(アドレス欄・右の疑問一覧)。ページは iframe で開き、postMessage でやりとり
mod claude;
mod page;
mod selftest;
mod store;

use std::path::PathBuf;

/// 起動引数のうち、-- で始まらない最初のもの(run.sh が絶対パスにして渡す)
#[tauri::command]
fn initial_path() -> Option<String> {
    std::env::args().skip(1).find(|a| !a.starts_with("--"))
}

#[tauri::command]
fn is_develop() -> bool {
    std::env::args().any(|a| a == "--develop")
}

/// アドレス欄の入力を絶対パスにする(~ の展開・存在確認)
#[tauri::command]
fn resolve(path: String) -> Result<String, String> {
    let p = path.trim().trim_matches('"').trim_matches('\'');
    let p = if let Some(rest) = p.strip_prefix("~/") {
        PathBuf::from(std::env::var("HOME").unwrap_or_default()).join(rest)
    } else if let Some(rest) = p.strip_prefix("file://") {
        PathBuf::from(percent_encoding::percent_decode_str(rest).decode_utf8_lossy().to_string())
    } else {
        PathBuf::from(p)
    };
    let abs = if p.is_absolute() { p } else { std::env::current_dir().unwrap().join(p) };
    abs.canonicalize()
        .map(|c| c.to_string_lossy().into_owned())
        .map_err(|e| format!("開けない: {} ({e})", abs.display()))
}

/// 初めて開いたときに出す見本(今日のフォルダの資料)
#[tauri::command]
fn sample_path() -> Option<String> {
    let p = std::env::current_dir().ok()?.join("arist_tensr_geo.html");
    p.exists().then(|| p.to_string_lossy().into_owned())
}

/// 「開く…」: Mac 標準のファイル選択(Tauri の dialog プラグインは手元の rustc より新しい版を要るため使わない)
#[tauri::command]
async fn pick_file() -> Option<String> {
    let out = std::process::Command::new("osascript")
        .args(["-e", r#"POSIX path of (choose file with prompt "疑問を書き込む HTML を選ぶ" of type {"public.html"})"#])
        .output()
        .ok()?;
    let p = String::from_utf8_lossy(&out.stdout).trim().to_string();
    (!p.is_empty()).then_some(p)
}

fn main() {
    if std::env::args().any(|a| a == "--selftest") {
        std::process::exit(selftest::run());
    }
    tauri::Builder::default()
        .manage(claude::Running::default())
        .register_uri_scheme_protocol("page", |_ctx, req| page::handle(req))
        .invoke_handler(tauri::generate_handler![
            initial_path,
            is_develop,
            resolve,
            sample_path,
            pick_file,
            store::load_notes,
            store::save_notes,
            claude::ask,
            claude::cancel,
        ])
        .run(tauri::generate_context!())
        .expect("起動に失敗した");
}
