//! 部屋の追加機能: 名前・チャット・入玉宣言・引き分け提案・接続状況・自動保存・棋譜の読み込み・内蔵エンジンの解析
use crate::room::*;
use crate::{defs, engine, jishogi, kif, kifparse};
use serde_json::Value;
use std::sync::{Arc, Mutex};
use std::time::Instant;

fn clean(s: &str, max: usize) -> String {
    s.chars().filter(|c| !c.is_control()).collect::<String>().trim().chars().take(max).collect()
}

impl Room {
    /// 画面へだけ伝える短い知らせ
    pub fn tell(&self, cid: u64, msg: &str) {
        if let Some(c) = self.clients.iter().find(|c| c.id == cid) {
            let _ = c.tx.send(serde_json::json!({"t": "notice", "msg": msg}).to_string());
        }
    }

    /// 追加のメッセージ。状態が変わったら true(全員に送り直す)
    pub fn ext(&mut self, t: &str, me: u8, cid: u64, v: &Value, _now: Instant) -> bool {
        match t {
            "ping" => {
                if let Some(c) = self.clients.iter().find(|c| c.id == cid) {
                    let _ = c.tx.send(serde_json::json!({"t": "pong", "ts": v["ts"]}).to_string());
                }
                false
            }
            "go" => {
                // 復元した部屋の開始。ホストだけが押せる。ここで初めて時計が動く
                let host = self.seats[me as usize].as_ref().is_some_and(|s| s.host);
                if self.status == Status::Waiting && self.hold && host && self.seats.iter().all(|s| s.is_some()) {
                    self.hold = false;
                    self.status = Status::Playing;
                    self.restart_turn(_now);
                    return true;
                }
                false
            }
            "rtt" => {
                self.rtt[me as usize] = v["ms"].as_u64().map(|x| x.min(60_000) as u32);
                true
            }
            "name" => {
                let n = clean(v["name"].as_str().unwrap_or(""), defs::NAME_MAX);
                if let Some(s) = self.seats[me as usize].as_mut() {
                    s.name = (!n.is_empty()).then_some(n);
                }
                true
            }
            "chat" => {
                let text = clean(v["text"].as_str().unwrap_or(""), defs::CHAT_MAX);
                if !text.is_empty() {
                    self.chat.push((me, text));
                    self.chat_total += 1;
                    if self.chat.len() > defs::CHAT_KEEP {
                        self.chat.remove(0);
                    }
                }
                true
            }
            "declare" => {
                self.declare(me, cid);
                true
            }
            "draw_req" => {
                if self.status == Status::Playing && self.draw_req.is_none() {
                    self.draw_req = Some(me);
                }
                true
            }
            "draw_ans" => {
                if let Some(r) = self.draw_req.filter(|&r| r != me) {
                    self.draw_req = None;
                    if v["ok"].as_bool() == Some(true) && self.status == Status::Playing {
                        let _ = r;
                        self.finish(None, "引き分け合意");
                    }
                }
                true
            }
            "analyze" if self.status == Status::Over => {
                self.analysis_on = v["on"].as_bool().unwrap_or(true);
                true
            }
            _ => false,
        }
    }

    fn declare(&mut self, me: u8, cid: u64) {
        if self.status != Status::Playing || self.cursor != self.moves.len() {
            return;
        }
        let pos = self.positions.last().unwrap();
        if pos.turn != me {
            return self.tell(cid, "入玉宣言は自分の手番にだけできます");
        }
        let d = jishogi::decl_info(pos, me);
        if d.ok() {
            self.finish(Some(me), "入玉宣言");
            return;
        }
        let why = if !d.king_in {
            "玉が敵陣(3段目まで)に入っていません".to_string()
        } else if d.in_check {
            "王手がかかっています".to_string()
        } else if d.count < 10 {
            format!("敵陣の駒が{}枚です(玉を除いて10枚以上必要)", d.count)
        } else {
            format!("{}点です({}点以上必要)", d.pts, d.need)
        };
        self.tell(cid, &format!("宣言できません: {why}"));
    }

    /// 終局したとき、棋譜をこのPCの games/ に保存する
    pub fn autosave_now(&mut self) {
        if !self.autosave {
            return;
        }
        let safe = |s: String| s.chars().filter(|c| c.is_alphanumeric()).collect::<String>();
        let stamp = self.started_at.replace('/', "-").replace(' ', "_").replace(':', "");
        let file = format!("{stamp}_{}_{}-{}.kif", self.id, safe(self.name(0)), safe(self.name(1)));
        let ok = std::fs::create_dir_all(defs::GAMES_DIR).is_ok() && std::fs::write(std::path::Path::new(defs::GAMES_DIR).join(&file), self.kif()).is_ok();
        self.saved = ok.then_some(file);
    }

    /// 読み込んだ棋譜から、終局後(感想戦)の部屋にする
    pub fn load(&mut self, p: kifparse::Parsed) {
        let n = p.moves.len();
        self.gave_check = (0..n).map(|i| p.positions[i + 1].in_check(p.positions[i + 1].turn)).collect();
        self.positions = p.positions;
        self.moves = p.moves;
        self.texts = p.texts;
        self.used = p.used;
        self.clocks = vec![[0; 2]; n + 1];
        self.evals = vec![None; n + 1];
        self.cursor = 0;
        self.status = Status::Over;
        self.result = Some(GameResult { winner: p.winner, reason: p.reason });
        self.record = Some(Record { texts: self.texts.clone(), used: self.used.clone() });
        self.names_override = p.names;
        self.loaded = true;
    }

    /// 読み込んだ棋譜の upto 手目までを、時計つきの対局として再開する(落ちた対局の復元用)。
    /// 各手の消費時間(棋譜の「( 0:05/…」)から、持ち時間を最初から計算し直す。2人そろうと connect() が時計を動かす
    pub fn resume(&mut self, mut p: kifparse::Parsed, upto: usize) {
        p.moves.truncate(upto);
        p.texts.truncate(upto);
        p.used.truncate(upto);
        p.positions.truncate(upto + 1);
        let mut clk = [self.settings.main_ms; 2];
        let mut clocks = vec![clk];
        for i in 0..upto {
            if self.settings.timed() {
                let c = p.positions[i].turn as usize;
                clk[c] = clk[c].saturating_sub(p.used[i]);
            }
            clocks.push(clk);
        }
        self.gave_check = (0..upto).map(|i| p.positions[i + 1].in_check(p.positions[i + 1].turn)).collect();
        self.positions = p.positions;
        self.moves = p.moves;
        self.texts = p.texts;
        self.used = p.used;
        self.clocks = clocks;
        self.evals = vec![None; upto + 1];
        self.cursor = upto;
        self.status = Status::Waiting;
        self.hold = true;
        self.result = None;
        self.record = None;
    }

    /// 解析の仕事(重いので別スレッドで)。(評価値の計算, 候補手の計算) を始める必要があれば true
    pub fn take_jobs(&mut self) -> (bool, bool) {
        if !self.analysis_on || self.status != Status::Over {
            return (false, false);
        }
        let mut eval = false;
        if !self.eval_busy && self.evals.iter().any(|e| e.is_none()) {
            self.eval_busy = true;
            eval = true;
        }
        let stale = self.cands.as_ref().map_or(true, |c| c.ply != self.cursor || c.pos != self.positions[self.cursor]);
        let mut cands = false;
        if stale && !self.cands_busy {
            self.cands_busy = true;
            cands = true;
        }
        (eval, cands)
    }
}

/// 全局面の評価値を、先頭から順に埋める
pub fn run_eval(room: Arc<Mutex<Room>>) {
    loop {
        let (i, pos) = {
            let mut r = room.lock().unwrap();
            let next = if r.analysis_on && r.status == Status::Over { r.evals.iter().position(|e| e.is_none()) } else { None };
            match next {
                Some(i) => (i, r.positions[i].clone()),
                None => {
                    r.eval_busy = false;
                    return;
                }
            }
        };
        let sc = engine::score(&pos, defs::EVAL_DEPTH, defs::EVAL_NODES);
        let sente = if pos.turn == 0 { sc } else { -sc };
        let mut r = room.lock().unwrap();
        if r.positions.get(i) == Some(&pos) {
            r.evals[i] = Some(sente);
            r.broadcast(Instant::now());
        }
    }
}

/// 表示中の局面の候補手(上位3手)。表示する局面が変わったら、続けて計算し直す
pub fn run_cands(room: Arc<Mutex<Room>>) {
    loop {
        let (ply, pos, prev_to) = {
            let mut r = room.lock().unwrap();
            let ply = r.cursor;
            let fresh = r.cands.as_ref().is_some_and(|c| c.ply == ply && c.pos == r.positions[ply]);
            if !r.analysis_on || r.status != Status::Over || fresh {
                r.cands_busy = false;
                return;
            }
            (ply, r.positions[ply].clone(), ply.checked_sub(1).map(|i| r.moves[i].to))
        };
        let top = engine::candidates(&pos, 3, defs::CAND_DEPTH, defs::CAND_NODES);
        let list = top
            .iter()
            .map(|(m, s)| (kif::move_text(&pos, m, prev_to), if pos.turn == 0 { *s } else { -*s }))
            .collect();
        let mut r = room.lock().unwrap();
        r.cands = Some(Cands { ply, pos, list });
        r.broadcast(Instant::now());
    }
}
