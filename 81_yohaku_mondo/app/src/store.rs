// 疑問の保存。ページごとに notes/<ファイル名>_<パスのハッシュ>.json(画面が読む)と .md(人と Claude が読む)。
// md の中身は画面側(app.js の toMarkdown)が作って渡す。ここは書くだけ。
use serde_json::{json, Value};
use std::path::{Path, PathBuf};

fn notes_dir() -> PathBuf {
    std::env::current_dir().unwrap().join("notes")
}

/// FNV-1a(Rust の版で変わらないハッシュ)
fn fnv(s: &str) -> u32 {
    let mut h: u32 = 0x811c9dc5;
    for b in s.bytes() {
        h ^= b as u32;
        h = h.wrapping_mul(0x01000193);
    }
    h
}

pub fn slug(page: &str) -> String {
    let stem = Path::new(page).file_stem().and_then(|s| s.to_str()).unwrap_or("page");
    format!("{stem}_{:08x}", fnv(page))
}

#[tauri::command]
pub fn load_notes(page: String) -> Result<Value, String> {
    let f = notes_dir().join(format!("{}.json", slug(&page)));
    match std::fs::read_to_string(&f) {
        Ok(s) => serde_json::from_str(&s).map_err(|e| format!("{}: {e}", f.display())),
        Err(_) => Ok(json!({ "page": page, "notes": [] })),
    }
}

/// 保存先の md のパスを返す(画面に出して、Claude Code からも読めることを示す)
#[tauri::command]
pub fn save_notes(page: String, data: Value, md: String) -> Result<String, String> {
    let dir = notes_dir();
    std::fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    let base = dir.join(slug(&page));
    let json = serde_json::to_string_pretty(&data).map_err(|e| e.to_string())?;
    std::fs::write(base.with_extension("json"), json).map_err(|e| e.to_string())?;
    std::fs::write(base.with_extension("md"), md).map_err(|e| e.to_string())?;
    Ok(base.with_extension("md").to_string_lossy().into_owned())
}
