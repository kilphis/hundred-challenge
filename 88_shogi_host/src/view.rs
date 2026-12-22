//! 画面に送る状態(JSON)。駒の動きの判定はここでは持たず、合法手の一覧をそのまま渡す
use crate::jishogi::decl_info;
use crate::room::{Room, Status};
use crate::shogi::KIND_STR;
use serde_json::{json, Value};
use std::time::Instant;

pub fn state(r: &Room, now: Instant) -> Value {
    let pos = &r.positions[r.cursor];
    let at_end = r.cursor == r.moves.len();
    let board: Vec<Value> = pos.b.iter().map(|p| p.map_or(Value::Null, |p| json!([p.c, KIND_STR[p.k as usize]]))).collect();
    let legal: Vec<Value> = if r.status == Status::Waiting {
        vec![]
    } else {
        pos.legal_moves().iter().map(|m| json!([m.from, m.to, m.promote as u8, m.kind])).collect()
    };
    let last = if r.cursor > 0 { let m = &r.moves[r.cursor - 1]; json!([m.from, m.to]) } else { Value::Null };
    let (m0, b0) = r.clock_left(0, now);
    let (m1, b1) = r.clock_left(1, now);
    let status = match r.status {
        Status::Waiting => "waiting",
        Status::Playing => "playing",
        Status::Over => "over",
    };
    let result = r.result.as_ref().map_or(Value::Null, |x| json!({"winner": x.winner.map_or(-1, |w| w as i32), "reason": x.reason}));
    let away = |c: usize| if r.last_pr[c] { Value::Null } else { r.away_since[c].map_or(Value::Null, |t| json!(now.saturating_duration_since(t).as_millis() as u64)) };
    let decl = |c: u8| {
        let d = decl_info(pos, c);
        json!({"kingIn": d.king_in, "count": d.count, "pts": d.pts, "need": d.need, "ok": d.ok()})
    };
    let cands = match &r.cands {
        Some(c) if c.ply == r.cursor && c.pos == *pos => json!(c.list.iter().map(|(t, s)| json!([t, s])).collect::<Vec<_>>()),
        _ => Value::Null,
    };
    json!({
        "t": "state",
        "room": r.id,
        "status": status,
        "result": result,
        "board": board,
        "hand": pos.hand,
        "turn": pos.turn,
        "check": pos.in_check(pos.turn),
        "last": last,
        "cursor": r.cursor,
        "atEnd": at_end,
        "kifu": r.texts,
        "legal": legal,
        "clock": {
            "timed": r.settings.timed(),
            "main": [m0, m1], "byo": [b0, b1],
            "running": if r.status == Status::Playing && !r.paused() { pos.turn as i32 } else { -1 },
            "paused": r.paused(),
            "byoTotal": r.settings.byo_ms,
        },
        "undo": r.undo_req.map_or(-1, |c| c as i32),
        "again": r.again,
        "names": [r.name(0), r.name(1)],
        "present": r.last_pr,
        "away": [away(0), away(1)],
        "rtt": r.rtt,
        "watchers": r.clients.iter().filter(|k| k.role == crate::room::Role::Watcher).count(),
        "drawReq": r.draw_req.map_or(-1, |c| c as i32),
        "decl": [decl(0), decl(1)],
        "chat": r.chat.iter().map(|(c, t)| json!([c, t])).collect::<Vec<_>>(),
        "chatN": r.chat_total,
        "furigoma": r.furigoma,
        "saved": r.saved,
        "loaded": r.loaded,
        "hold": r.hold,
        "seated": r.seats.iter().all(|s| s.is_some()),
        "analysis": {"on": r.analysis_on, "evals": r.evals, "cands": cands},
        "label": r.settings.label(),
    })
}
