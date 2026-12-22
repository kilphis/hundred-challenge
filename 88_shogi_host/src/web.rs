//! HTTP の入口: 画面・部屋の作成・招待用 QR・棋譜・WebSocket
use crate::defs;
use crate::room::{Room, Settings};
use crate::App;
use axum::extract::ws::{Message, WebSocket, WebSocketUpgrade};
use axum::extract::{ConnectInfo, Path, Query, State};
use axum::http::{header, HeaderMap, StatusCode};
use axum::response::{IntoResponse, Response};
use axum::routing::{get, post};
use axum::{Json, Router};
use serde::Deserialize;
use serde_json::json;
use std::net::SocketAddr;
use std::sync::atomic::Ordering;
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

type S = State<Arc<App>>;

const INDEX: &str = include_str!("../web/index.html");
const JS: &str = include_str!("../web/app.js");
const CSS: &str = include_str!("../web/style.css");
const DRAW: &str = include_str!("../web/draw.js");
const EXT: &str = include_str!("../web/ext.js");

pub fn routes(app: Arc<App>) -> Router {
    let mut r = Router::new()
        .route("/", get(index))
        .route("/app.js", get(|| async { ([(header::CONTENT_TYPE, "text/javascript; charset=utf-8"), (header::CACHE_CONTROL, "no-store")], JS) }))
        .route("/ext.js", get(|| async { ([(header::CONTENT_TYPE, "text/javascript; charset=utf-8"), (header::CACHE_CONTROL, "no-store")], EXT) }))
        .route("/draw.js", get(|| async { ([(header::CONTENT_TYPE, "text/javascript; charset=utf-8"), (header::CACHE_CONTROL, "no-store")], DRAW) }))
        .route("/style.css", get(|| async { ([(header::CONTENT_TYPE, "text/css; charset=utf-8"), (header::CACHE_CONTROL, "no-store")], CSS) }))
        .route("/api/info", get(info))
        .route("/api/rooms", post(create_room))
        .route("/api/import", post(import_kif))
        .route("/api/resume", post(resume_kif))
        .route("/api/games", get(games))
        .route("/api/game/{file}", get(game_file))
        .route("/api/room/{id}", get(room_exists))
        .route("/api/kif/{id}", get(kif))
        .route("/api/qr", get(qr))
        .route("/ws/{id}", get(ws));
    if app.develop {
        r = r
            .route("/devkit/dev.js", get(dev_js))
            .route("/devkit/save", post(dev_save))
            .route("/devkit/log/{id}", get(dev_log));
    }
    r.with_state(app)
}

/// ホスト = このPC自身(ループバックから、転送ヘッダーなし)。トンネル経由はヘッダーが付くので除く
fn is_host(addr: &SocketAddr, h: &HeaderMap) -> bool {
    addr.ip().is_loopback() && ["x-forwarded-for", "cf-connecting-ip", "forwarded", "x-real-ip"].iter().all(|k| !h.contains_key(*k))
}

async fn index(State(app): S) -> impl IntoResponse {
    let mut html = INDEX.to_string();
    if app.develop {
        let tag = r#"<script src="/devkit/dev.js" data-app="88" data-save="/devkit/save" data-log="/devkit/log/"></script></head>"#;
        html = html.replacen("</head>", tag, 1);
    }
    ([(header::CONTENT_TYPE, "text/html; charset=utf-8"), (header::CACHE_CONTROL, "no-store")], html)
}

async fn info(State(app): S, ConnectInfo(a): ConnectInfo<SocketAddr>, h: HeaderMap) -> impl IntoResponse {
    Json(json!({"host": is_host(&a, &h), "lan": app.lan, "public": app.public}))
}

#[derive(Deserialize)]
struct NewRoom {
    side: String,
    main_min: u32,
    byo_sec: u32,
    name: Option<String>,
}

/// 対局を作れるのはホスト(このPC自身)だけ
fn host_guard(a: &SocketAddr, h: &HeaderMap) -> Option<Response> {
    if !is_host(a, h) {
        return Some((StatusCode::FORBIDDEN, "対局を作れるのはホストだけです").into_response());
    }
    // 他のサイトのページから勝手に作られないよう、Origin が付いていれば Host と同じか確かめる
    if let Some(o) = h.get(header::ORIGIN).and_then(|v| v.to_str().ok()) {
        let host = h.get(header::HOST).and_then(|v| v.to_str().ok()).unwrap_or("");
        if o.split("://").nth(1) != Some(host) {
            return Some((StatusCode::FORBIDDEN, "bad origin").into_response());
        }
    }
    None
}

fn clean_name(n: &Option<String>) -> Option<String> {
    let s: String = n.as_deref().unwrap_or("").chars().filter(|c| !c.is_control()).collect::<String>().trim().chars().take(defs::NAME_MAX).collect();
    (!s.is_empty()).then_some(s)
}

/// 部屋を登録して、ホストに渡す情報を返す。side は black / white / furigoma(振り駒) / それ以外はランダム
fn register(app: &App, side: &str, settings: Settings, name: &Option<String>, prepare: impl FnOnce(&mut Room)) -> Response {
    let mut rooms = app.rooms.lock().unwrap();
    if rooms.len() >= defs::MAX_ROOMS {
        return (StatusCode::TOO_MANY_REQUESTS, "部屋が多すぎます").into_response();
    }
    // 振り駒: 5枚投げて、歩が3枚以上ならホストが先手
    let coins: [bool; 5] = std::array::from_fn(|_| rand::random());
    let color = match side {
        "black" => 0,
        "white" => 1,
        "furigoma" => if coins.iter().filter(|&&c| c).count() >= 3 { 0 } else { 1 },
        _ => rand::random::<u8>() & 1,
    };
    let n = app.next_id.fetch_add(1, Ordering::Relaxed);
    let id: String = crate::room::token().chars().take(5).collect::<String>() + &n.to_string();
    let tok = crate::room::token();
    let mut room = Room::new(id.clone(), settings, color, tok.clone());
    room.autosave = true;
    if side == "furigoma" {
        room.furigoma = Some(coins);
    }
    if let Some(s) = room.seats[color as usize].as_mut() {
        s.name = clean_name(name);
    }
    prepare(&mut room);
    rooms.insert(id.clone(), Arc::new(Mutex::new(room)));
    Json(json!({"id": id, "token": tok, "color": color})).into_response()
}

async fn create_room(State(app): S, ConnectInfo(a): ConnectInfo<SocketAddr>, h: HeaderMap, Json(b): Json<NewRoom>) -> Response {
    if let Some(r) = host_guard(&a, &h) {
        return r;
    }
    let settings = Settings { main_ms: b.main_min.min(defs::MAX_MAIN_MIN) * 60_000, byo_ms: b.byo_sec.min(defs::MAX_BYO_SEC) * 1000 };
    register(&app, &b.side, settings, &b.name, |_| {})
}

#[derive(Deserialize)]
struct Import {
    text: String,
    side: String,
    name: Option<String>,
}

/// 棋譜(KIF)を読み込んで、感想戦の部屋を作る
async fn import_kif(State(app): S, ConnectInfo(a): ConnectInfo<SocketAddr>, h: HeaderMap, Json(b): Json<Import>) -> Response {
    if let Some(r) = host_guard(&a, &h) {
        return r;
    }
    if b.text.len() > defs::KIF_MAX_BYTES {
        return (StatusCode::PAYLOAD_TOO_LARGE, "棋譜が大きすぎます").into_response();
    }
    let parsed = match crate::kifparse::parse(&b.text) {
        Ok(p) => p,
        Err(e) => return (StatusCode::BAD_REQUEST, e).into_response(),
    };
    register(&app, &b.side, Settings { main_ms: 0, byo_ms: 0 }, &b.name, |r| r.load(parsed))
}

#[derive(Deserialize)]
struct Resume {
    text: String,
    upto: usize,
    side: String,
    main_min: u32,
    byo_sec: u32,
    name: Option<String>,
}

/// 棋譜の upto 手目までを、時計つきの対局として再開する部屋を作る(ホストの席は side、相手の席は空)
async fn resume_kif(State(app): S, ConnectInfo(a): ConnectInfo<SocketAddr>, h: HeaderMap, Json(b): Json<Resume>) -> Response {
    if let Some(r) = host_guard(&a, &h) {
        return r;
    }
    if b.text.len() > defs::KIF_MAX_BYTES {
        return (StatusCode::PAYLOAD_TOO_LARGE, "棋譜が大きすぎます").into_response();
    }
    let parsed = match crate::kifparse::parse(&b.text) {
        Ok(p) => p,
        Err(e) => return (StatusCode::BAD_REQUEST, e).into_response(),
    };
    if b.upto == 0 || b.upto > parsed.moves.len() {
        return (StatusCode::BAD_REQUEST, format!("upto は 1〜{} で指定してください", parsed.moves.len())).into_response();
    }
    let settings = Settings { main_ms: b.main_min.min(defs::MAX_MAIN_MIN) * 60_000, byo_ms: b.byo_sec.min(defs::MAX_BYO_SEC) * 1000 };
    let upto = b.upto;
    register(&app, &b.side, settings, &b.name, |r| r.resume(parsed, upto))
}

/// 自動保存された棋譜の一覧(新しい順)
async fn games(ConnectInfo(a): ConnectInfo<SocketAddr>, h: HeaderMap) -> Response {
    if let Some(r) = host_guard(&a, &h) {
        return r;
    }
    let mut names: Vec<String> = std::fs::read_dir(defs::GAMES_DIR)
        .map(|d| d.filter_map(|e| e.ok()).filter_map(|e| e.file_name().into_string().ok()).filter(|n| n.ends_with(".kif")).collect())
        .unwrap_or_default();
    names.sort_by(|a, b| b.cmp(a));
    names.truncate(30);
    Json(json!({"files": names})).into_response()
}

async fn game_file(ConnectInfo(a): ConnectInfo<SocketAddr>, h: HeaderMap, Path(file): Path<String>) -> Response {
    if let Some(r) = host_guard(&a, &h) {
        return r;
    }
    if !file.ends_with(".kif") || file.contains(['/', '\\']) || file.contains("..") {
        return StatusCode::NOT_FOUND.into_response();
    }
    match std::fs::read(std::path::Path::new(defs::GAMES_DIR).join(&file)) {
        Ok(b) => ([(header::CONTENT_TYPE, "text/plain; charset=utf-8")], b).into_response(),
        Err(_) => StatusCode::NOT_FOUND.into_response(),
    }
}

fn find(app: &App, id: &str) -> Option<Arc<Mutex<Room>>> {
    app.rooms.lock().unwrap().get(id).cloned()
}

async fn room_exists(State(app): S, Path(id): Path<String>) -> impl IntoResponse {
    Json(json!({"ok": find(&app, &id).is_some()}))
}

async fn kif(State(app): S, Path(id): Path<String>) -> Response {
    let Some(r) = find(&app, &id) else { return StatusCode::NOT_FOUND.into_response() };
    let text = r.lock().unwrap().kif();
    ([(header::CONTENT_TYPE, "text/plain; charset=utf-8"), (header::CONTENT_DISPOSITION, "attachment; filename=\"shogi.kif\"")], text).into_response()
}

#[derive(Deserialize)]
struct Qr {
    u: String,
}

async fn qr(Query(q): Query<Qr>) -> Response {
    if q.u.len() > 300 {
        return StatusCode::BAD_REQUEST.into_response();
    }
    match qrcode::QrCode::new(q.u.as_bytes()) {
        Ok(c) => {
            let svg = c.render::<qrcode::render::svg::Color>().min_dimensions(180, 180).build();
            ([(header::CONTENT_TYPE, "image/svg+xml")], svg).into_response()
        }
        Err(_) => StatusCode::BAD_REQUEST.into_response(),
    }
}

#[derive(Deserialize)]
struct WsQ {
    token: Option<String>,
}

async fn ws(State(app): S, Path(id): Path<String>, Query(q): Query<WsQ>, up: WebSocketUpgrade) -> Response {
    let Some(room) = find(&app, &id) else { return StatusCode::NOT_FOUND.into_response() };
    let cid = app.next_id.fetch_add(1, Ordering::Relaxed);
    up.max_message_size(4096).on_upgrade(move |sock| serve_socket(sock, room, cid, q.token))
}

async fn serve_socket(mut sock: WebSocket, room: Arc<Mutex<Room>>, cid: u64, token: Option<String>) {
    let (tx, mut rx) = tokio::sync::mpsc::unbounded_channel::<String>();
    room.lock().unwrap().connect(cid, tx, token.as_deref(), Instant::now());
    // WebSocket 自身の ping(ブラウザが自動で返す)で、回線が生きているか見る。wifi が切れると返事が途絶える
    let mut beat = tokio::time::interval(Duration::from_secs(3));
    loop {
        tokio::select! {
            inc = sock.recv() => match inc {
                Some(Ok(Message::Text(t))) => {
                    room.lock().unwrap().handle(cid, t.as_str(), Instant::now());
                    start_jobs(&room);
                }
                Some(Ok(Message::Close(_))) | None | Some(Err(_)) => break,
                Some(Ok(_)) => room.lock().unwrap().touch(cid, Instant::now()),
            },
            out = rx.recv() => match out {
                Some(s) => if sock.send(Message::Text(s.into())).await.is_err() { break },
                None => break,
            },
            _ = beat.tick() => if sock.send(Message::Ping(Vec::new().into())).await.is_err() { break },
        }
    }
    room.lock().unwrap().disconnect(cid, Instant::now());
}

/// 解析(内蔵エンジン)は重いので、別スレッドで走らせる
fn start_jobs(room: &Arc<Mutex<Room>>) {
    let (eval, cands) = room.lock().unwrap().take_jobs();
    if eval {
        let r = room.clone();
        std::thread::spawn(move || crate::room_ext::run_eval(r));
    }
    if cands {
        let r = room.clone();
        std::thread::spawn(move || crate::room_ext::run_cands(r));
    }
}

// ---- 開発モード(--develop のときだけ) ----

fn id_ok(s: &str) -> bool {
    !s.is_empty() && s.len() <= 80 && s.chars().all(|c| c.is_ascii_alphanumeric() || c == '_' || c == '-')
}

async fn dev_js(State(app): S) -> Response {
    match std::fs::read(std::path::Path::new(&app.devkit).join("dev.js")) {
        Ok(b) => ([(header::CONTENT_TYPE, "text/javascript; charset=utf-8")], b).into_response(),
        Err(_) => StatusCode::NOT_FOUND.into_response(),
    }
}

async fn dev_save(body: axum::body::Bytes) -> Response {
    if body.len() > 20 << 20 {
        return StatusCode::PAYLOAD_TOO_LARGE.into_response();
    }
    let id = serde_json::from_slice::<serde_json::Value>(&body).ok().and_then(|v| v["id"].as_str().map(String::from));
    let Some(id) = id.filter(|i| id_ok(i)) else { return (StatusCode::BAD_REQUEST, "bad id").into_response() };
    let _ = std::fs::create_dir_all("feedback");
    let _ = std::fs::write(format!("feedback/{id}.json"), &body);
    "ok".into_response()
}

async fn dev_log(Path(id): Path<String>) -> Response {
    if !id_ok(&id) {
        return StatusCode::NOT_FOUND.into_response();
    }
    match std::fs::read(format!("feedback/{id}.json")) {
        Ok(b) => ([(header::CONTENT_TYPE, "application/json")], b).into_response(),
        Err(_) => StatusCode::NOT_FOUND.into_response(),
    }
}
