// page://localhost/<絶対パス> の配信。
// HTML なら </body> の前に annotate.js を差し込むので、元のファイルは一切書き換えない。
// 相対パスの画像・CSS も同じ scheme で解決されるので、そのまま表示される。
// /__devkit/ 以下は開発モード(_devkit/dev.js)の配信と記録の受け口。
use percent_encoding::percent_decode_str;
use std::path::{Path, PathBuf};
use tauri::http::{Request, Response};

const ANNOTATE: &str = include_str!("../ui/annotate.js");

pub fn handle(req: Request<Vec<u8>>) -> Response<Vec<u8>> {
    if req.method() == "OPTIONS" {
        return resp(204, "text/plain", vec![]);
    }
    let path = percent_decode_str(req.uri().path()).decode_utf8_lossy().to_string();
    if let Some(rest) = path.strip_prefix("/__devkit/") {
        return devkit(rest, &req);
    }
    let file = PathBuf::from(&path);
    match std::fs::read(&file) {
        Ok(bytes) => {
            let mime = mime_of(&file);
            if mime.starts_with("text/html") {
                let html = inject(&String::from_utf8_lossy(&bytes));
                resp(200, mime, html.into_bytes())
            } else {
                resp(200, mime, bytes)
            }
        }
        Err(e) => resp(404, "text/plain; charset=utf-8", format!("読めない: {path}\n{e}").into_bytes()),
    }
}

pub fn inject(html: &str) -> String {
    let tag = format!("<script data-yohaku>{ANNOTATE}</script>");
    match html.rfind("</body>") {
        Some(i) => format!("{}{}{}", &html[..i], tag, &html[i..]),
        None => format!("{html}{tag}"),
    }
}

fn mime_of(p: &Path) -> &'static str {
    match p.extension().and_then(|e| e.to_str()).unwrap_or("").to_ascii_lowercase().as_str() {
        "html" | "htm" => "text/html; charset=utf-8",
        "css" => "text/css; charset=utf-8",
        "js" | "mjs" => "text/javascript; charset=utf-8",
        "json" => "application/json",
        "svg" => "image/svg+xml",
        "png" => "image/png",
        "jpg" | "jpeg" => "image/jpeg",
        "gif" => "image/gif",
        "webp" => "image/webp",
        "woff2" => "font/woff2",
        "woff" => "font/woff",
        "wasm" => "application/wasm",
        "md" | "txt" => "text/plain; charset=utf-8",
        "pdf" => "application/pdf",
        _ => "application/octet-stream",
    }
}

fn resp(code: u16, mime: &str, body: Vec<u8>) -> Response<Vec<u8>> {
    Response::builder()
        .status(code)
        .header("Content-Type", mime)
        .header("Access-Control-Allow-Origin", "*")
        .header("Access-Control-Allow-Headers", "content-type")
        .header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        .header("Cache-Control", "no-store")
        .body(body)
        .unwrap()
}

/// 開発モード。run.sh が日のフォルダで起動するので、相対で ../_devkit と feedback/ を使う。
fn devkit(rest: &str, req: &Request<Vec<u8>>) -> Response<Vec<u8>> {
    let safe = |s: &str| s.chars().all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_');
    if rest == "dev.js" {
        return match std::fs::read("../_devkit/dev.js") {
            Ok(b) => resp(200, "text/javascript; charset=utf-8", b),
            Err(e) => resp(404, "text/plain", e.to_string().into_bytes()),
        };
    }
    if rest == "save" {
        let v: serde_json::Value = serde_json::from_slice(req.body()).unwrap_or_default();
        let id = v["id"].as_str().unwrap_or("noid").to_string();
        if !safe(&id) {
            return resp(400, "text/plain", b"bad id".to_vec());
        }
        let _ = std::fs::create_dir_all("feedback");
        return match std::fs::write(format!("feedback/{id}.json"), req.body()) {
            Ok(_) => resp(200, "application/json", br#"{"ok":true}"#.to_vec()),
            Err(e) => resp(500, "text/plain", e.to_string().into_bytes()),
        };
    }
    if let Some(id) = rest.strip_prefix("log/") {
        if safe(id) {
            if let Ok(b) = std::fs::read(format!("feedback/{id}.json")) {
                return resp(200, "application/json", b);
            }
        }
    }
    resp(404, "text/plain", b"not found".to_vec())
}
