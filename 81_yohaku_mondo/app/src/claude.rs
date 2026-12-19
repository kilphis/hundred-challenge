// claude -p(サブスクの Claude Code をヘッドレスで)を起動し、答えを流す。
//
// 起動のしかた(day81 で確かめた)
//   - cwd は vault の外の一時フォルダ。vault で起動すると、つぶやきの書き写しや自動 commit のフックが動く
//   - --setting-sources project で、ユーザー設定(~/.claude/settings.json)のフックも読まない
//   - --allowedTools Read,Grep,Glob と --add-dir <HTML のフォルダ> で、資料を読むことだけを許す
//   - プロンプトは stdin で渡す(--add-dir が後ろの引数を全部パスとして飲み込むため)
//   - 追い質問は --resume <session_id> で同じ会話を続ける
use serde_json::{json, Value};
use std::collections::HashMap;
use std::io::{BufRead, BufReader, Read, Write};
use std::path::Path;
use std::process::{Command, Stdio};
use std::sync::{Arc, Mutex};
use tauri::{AppHandle, Emitter, State};

/// 疑問の id → 走っている claude の pid(止めるため)
#[derive(Default)]
pub struct Running(pub Arc<Mutex<HashMap<String, u32>>>);

pub struct Ask {
    pub page: String,
    pub prompt: String,
    pub system: String,
    pub model: String,
    pub session: Option<String>,
}

/// claude を起動して、出てきたものを順に on(kind, 中身) で渡す。終わるまで戻らない。
/// kind: session / delta / tool / done / error
pub fn run(a: &Ask, on_pid: impl FnOnce(u32), mut on: impl FnMut(&str, Value)) {
    let work = std::env::temp_dir().join("yohaku-claude");
    let _ = std::fs::create_dir_all(&work);
    let dir = Path::new(&a.page).parent().unwrap_or(Path::new("/"));
    let bin = std::env::var("CLAUDE_BIN").unwrap_or_else(|_| "claude".into());
    let mut cmd = Command::new(bin);
    cmd.current_dir(&work)
        .args(["-p", "--model", &a.model, "--setting-sources", "project"])
        .args(["--output-format", "stream-json", "--verbose", "--include-partial-messages"])
        .args(["--allowedTools", "Read,Grep,Glob", "--append-system-prompt", &a.system]);
    if let Some(s) = &a.session {
        cmd.args(["--resume", s]);
    }
    cmd.arg("--add-dir").arg(dir);
    cmd.stdin(Stdio::piped()).stdout(Stdio::piped()).stderr(Stdio::piped());

    let mut child = match cmd.spawn() {
        Ok(c) => c,
        Err(e) => return on("error", json!(format!("claude を起動できない: {e}"))),
    };
    on_pid(child.id());
    if let Some(mut stdin) = child.stdin.take() {
        let _ = stdin.write_all(a.prompt.as_bytes());
    }
    let mut finished = false;
    for line in BufReader::new(child.stdout.take().unwrap()).lines().map_while(Result::ok) {
        let Ok(v) = serde_json::from_str::<Value>(&line) else { continue };
        match v["type"].as_str().unwrap_or("") {
            "system" if v["subtype"] == "init" => on("session", v["session_id"].clone()),
            "stream_event" => {
                let ev = &v["event"];
                // サブエージェントの中の発言(parent_tool_use_id あり)は流さない
                if ev["type"] == "content_block_delta" && ev["delta"]["type"] == "text_delta" && v["parent_tool_use_id"].is_null() {
                    on("delta", ev["delta"]["text"].clone());
                }
            }
            "assistant" => {
                for b in v["message"]["content"].as_array().into_iter().flatten() {
                    if b["type"] == "tool_use" {
                        let inp = &b["input"];
                        let what = inp["file_path"].as_str().or(inp["pattern"].as_str()).unwrap_or("");
                        let what = Path::new(what).file_name().and_then(|s| s.to_str()).unwrap_or(what);
                        on("tool", json!(format!("{} {}", b["name"].as_str().unwrap_or("?"), what)));
                    }
                }
            }
            "result" => {
                finished = true;
                if v["is_error"] == true {
                    on("error", v["result"].clone());
                } else {
                    on("done", json!({ "text": v["result"], "session": v["session_id"] }));
                }
            }
            _ => {}
        }
    }
    let mut err = String::new();
    if let Some(mut e) = child.stderr.take() {
        let _ = e.read_to_string(&mut err);
    }
    let status = child.wait();
    if !finished {
        let why = if err.trim().is_empty() { format!("途中で終わった ({status:?})") } else { err };
        on("error", json!(why));
    }
}

#[tauri::command]
#[allow(clippy::too_many_arguments)]
pub fn ask(
    app: AppHandle,
    running: State<Running>,
    id: String,
    page: String,
    prompt: String,
    system: String,
    model: String,
    session: Option<String>,
) -> Result<(), String> {
    let map = running.0.clone();
    let a = Ask { page, prompt, system, model, session };
    std::thread::spawn(move || {
        let map2 = map.clone();
        let id2 = id.clone();
        run(
            &a,
            |pid| {
                map2.lock().unwrap().insert(id2, pid);
            },
            |kind, data| {
                let _ = app.emit("claude", json!({ "id": id, "kind": kind, "data": data }));
            },
        );
        map.lock().unwrap().remove(&id);
    });
    Ok(())
}

#[tauri::command]
pub fn cancel(running: State<Running>, id: String) -> bool {
    match running.0.lock().unwrap().get(&id) {
        Some(pid) => Command::new("kill").arg(pid.to_string()).status().is_ok(),
        None => false,
    }
}
