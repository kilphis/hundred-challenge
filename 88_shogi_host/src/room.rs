//! 1つの対局(部屋): 席・持ち時間・待った・感想戦。チャット・入玉宣言・解析などは room_ext.rs
use crate::{kif, shogi::*, view};
use rand::Rng;
use std::time::Instant;
use tokio::sync::mpsc::UnboundedSender;

#[derive(Clone, Copy)]
pub struct Settings {
    pub main_ms: u32,
    pub byo_ms: u32,
}
impl Settings {
    pub fn timed(&self) -> bool {
        self.main_ms + self.byo_ms > 0
    }
    pub fn label(&self) -> String {
        if !self.timed() {
            "無制限".into()
        } else {
            format!("{}分+{}秒", self.main_ms / 60000, self.byo_ms / 1000)
        }
    }
}

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Status {
    Waiting,
    Playing,
    Over,
}

#[derive(Clone)]
pub struct GameResult {
    pub winner: Option<u8>,
    pub reason: &'static str,
}

pub struct Seat {
    pub token: String,
    pub host: bool,
    pub name: Option<String>,
}

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Role {
    Player(u8),
    Watcher,
}

pub struct Client {
    pub id: u64,
    pub role: Role,
    pub tx: UnboundedSender<String>,
    /// 最後に何か(メッセージ・ping への応答)が届いた時刻。途絶えたら切断とみなす
    pub seen: Instant,
}

/// 終局時点の記録(感想戦で枝分かれしても、棋譜はこちらを書き出す)
pub struct Record {
    pub texts: Vec<String>,
    pub used: Vec<u32>,
}

/// 内蔵エンジンの候補手(評価値は先手から見た点)
pub struct Cands {
    pub ply: usize,
    pub pos: Position,
    pub list: Vec<(String, i32)>,
}

pub struct Room {
    pub id: String,
    pub settings: Settings,
    pub seats: [Option<Seat>; 2],
    pub status: Status,
    pub result: Option<GameResult>,
    pub positions: Vec<Position>, // positions[i] = i 手指した後
    pub moves: Vec<Move>,
    pub texts: Vec<String>,
    pub gave_check: Vec<bool>,
    pub used: Vec<u32>,
    pub clocks: Vec<[u32; 2]>, // clocks[i] = i 手指した後の、各自の持ち時間(ミリ秒)
    pub cursor: usize,
    pub turn_start: Instant,
    /// 今の手番のうち、どちらかが切断していて時計を止めていた時間(ミリ秒)と、止め始めた時刻
    pub paused_ms: u64,
    pub paused_since: Option<Instant>,
    pub undo_req: Option<u8>,
    pub draw_req: Option<u8>,
    pub again: [bool; 2],
    pub record: Option<Record>,
    pub started_at: String,
    pub clients: Vec<Client>,
    pub idle_since: Instant,
    /// この時間(ミリ秒)何も届かない席は「切断中」(テストでは大きくする)
    pub live_ms: u64,
    pub last_pr: [bool; 2],
    pub away_since: [Option<Instant>; 2],
    pub rtt: [Option<u32>; 2],
    pub names_override: [Option<String>; 2],
    pub chat: Vec<(u8, String)>,
    pub chat_total: usize,
    pub furigoma: Option<[bool; 5]>,
    pub autosave: bool,
    pub saved: Option<String>,
    pub loaded: bool,
    /// 復元した部屋: 2人そろっても、ホストが「始める」を押すまで時計を動かさない
    pub hold: bool,
    pub evals: Vec<Option<i32>>,
    pub analysis_on: bool,
    pub cands: Option<Cands>,
    pub eval_busy: bool,
    pub cands_busy: bool,
}

pub fn token() -> String {
    const A: &[u8] = b"abcdefghijkmnpqrstuvwxyz23456789";
    let mut r = rand::thread_rng();
    (0..20).map(|_| A[r.gen_range(0..A.len())] as char).collect()
}

impl Room {
    pub fn new(id: String, settings: Settings, host_color: u8, host_token: String) -> Room {
        let mut seats = [None, None];
        seats[host_color as usize] = Some(Seat { token: host_token, host: true, name: None });
        let mut r = Room {
            id,
            settings,
            seats,
            status: Status::Waiting,
            result: None,
            positions: vec![],
            moves: vec![],
            texts: vec![],
            gave_check: vec![],
            used: vec![],
            clocks: vec![],
            cursor: 0,
            turn_start: Instant::now(),
            paused_ms: 0,
            paused_since: None,
            undo_req: None,
            draw_req: None,
            again: [false; 2],
            record: None,
            started_at: kif::jst_now(),
            clients: vec![],
            idle_since: Instant::now(),
            live_ms: crate::defs::LIVE_MS,
            last_pr: [false; 2],
            away_since: [None, None],
            rtt: [None, None],
            names_override: [None, None],
            chat: vec![],
            chat_total: 0,
            furigoma: None,
            autosave: false,
            saved: None,
            loaded: false,
            hold: false,
            evals: vec![],
            analysis_on: false,
            cands: None,
            eval_busy: false,
            cands_busy: false,
        };
        r.reset_game();
        r
    }

    pub fn reset_game(&mut self) {
        self.positions = vec![Position::start()];
        self.moves.clear();
        self.texts.clear();
        self.gave_check.clear();
        self.used.clear();
        self.clocks = vec![[self.settings.main_ms; 2]];
        self.cursor = 0;
        self.result = None;
        self.record = None;
        self.undo_req = None;
        self.draw_req = None;
        self.again = [false; 2];
        self.started_at = kif::jst_now();
        self.names_override = [None, None];
        self.furigoma = None;
        self.saved = None;
        self.loaded = false;
        self.evals = vec![None];
        self.analysis_on = false;
        self.cands = None;
    }

    pub fn name(&self, c: usize) -> String {
        if let Some(n) = &self.names_override[c] {
            return n.clone();
        }
        match &self.seats[c] {
            Some(Seat { name: Some(n), .. }) => n.clone(),
            Some(s) if s.host => "ホスト".into(),
            Some(_) => "友人".into(),
            None => "(空席)".into(),
        }
    }

    pub fn present(&self, c: usize, now: Instant) -> bool {
        self.clients.iter().any(|k| k.role == Role::Player(c as u8) && (now.saturating_duration_since(k.seen).as_millis() as u64) < self.live_ms)
    }

    pub fn touch(&mut self, id: u64, now: Instant) {
        if let Some(c) = self.clients.iter_mut().find(|c| c.id == id) {
            c.seen = now;
        }
    }

    /// 席の在・不在を見直し、変わったら true。時計の一時停止(どちらかが切断中)もここで切り替える
    pub fn refresh_presence(&mut self, now: Instant) -> bool {
        let pr = [self.present(0, now), self.present(1, now)];
        let changed = pr != self.last_pr;
        for c in 0..2 {
            if pr[c] != self.last_pr[c] {
                self.away_since[c] = if pr[c] { None } else { Some(now) };
                if !pr[c] {
                    self.rtt[c] = None;
                }
            }
        }
        self.last_pr = pr;
        let want = self.status == Status::Playing && self.settings.timed() && !(pr[0] && pr[1]);
        match (want, self.paused_since) {
            (true, None) => self.paused_since = Some(now),
            (false, Some(t)) => {
                self.paused_ms += now.saturating_duration_since(t).as_millis() as u64;
                self.paused_since = None;
            }
            _ => {}
        }
        changed
    }

    pub fn paused(&self) -> bool {
        self.paused_since.is_some()
    }

    /// 手番が替わった(始まった)ときの時計の起点
    pub fn restart_turn(&mut self, now: Instant) {
        self.turn_start = now;
        self.paused_ms = 0;
        self.paused_since = None;
        self.refresh_presence(now);
    }

    /// 今の手番で使った時間(ミリ秒)。切断で止めていた分は含めない
    pub fn elapsed_ms(&self, now: Instant) -> u32 {
        let total = now.saturating_duration_since(self.turn_start).as_millis() as u64;
        let cur = self.paused_since.map_or(0, |t| now.saturating_duration_since(t).as_millis() as u64);
        total.saturating_sub(self.paused_ms + cur) as u32
    }

    pub fn connect(&mut self, id: u64, tx: UnboundedSender<String>, tok: Option<&str>, now: Instant) {
        let mut role = Role::Watcher;
        let mut new_token = None;
        if let Some(t) = tok {
            for c in 0..2 {
                if self.seats[c].as_ref().is_some_and(|s| s.token == t) {
                    role = Role::Player(c as u8);
                }
            }
        }
        if role == Role::Watcher && (self.status == Status::Waiting || self.loaded) {
            if let Some(c) = (0..2).find(|&c| self.seats[c].is_none()) {
                let t = token();
                self.seats[c] = Some(Seat { token: t.clone(), host: false, name: None });
                role = Role::Player(c as u8);
                new_token = Some(t);
            }
        }
        let you = match role {
            Role::Player(c) => c as i32,
            Role::Watcher => -1,
        };
        let _ = tx.send(serde_json::json!({"t": "hello", "you": you, "token": new_token}).to_string());
        self.clients.push(Client { id, role, tx, seen: now });
        if self.status == Status::Waiting && !self.hold && self.seats.iter().all(|s| s.is_some()) {
            self.status = Status::Playing;
            self.started_at = kif::jst_now();
            self.restart_turn(now);
        }
        self.refresh_presence(now);
        self.broadcast(now);
    }

    pub fn disconnect(&mut self, id: u64, now: Instant) {
        self.clients.retain(|c| c.id != id);
        self.idle_since = now;
        self.refresh_presence(now);
        self.broadcast(now);
    }

    pub fn is_idle(&self, now: Instant, secs: u64) -> bool {
        self.clients.is_empty() && now.duration_since(self.idle_since).as_secs() > secs
    }

    pub fn broadcast(&self, now: Instant) {
        let base = view::state(self, now);
        for c in &self.clients {
            let mut v = base.clone();
            v["you"] = match c.role {
                Role::Player(p) => (p as i32).into(),
                Role::Watcher => (-1).into(),
            };
            let _ = c.tx.send(v.to_string());
        }
    }

    /// 手番側の持ち時間(本体, 秒読み)の残り。now 時点
    pub fn clock_left(&self, c: usize, now: Instant) -> (u32, u32) {
        let main = self.clocks.last().map_or(0, |k| k[c]);
        let byo = self.settings.byo_ms;
        if self.status == Status::Playing && self.positions.last().is_some_and(|p| p.turn as usize == c) {
            let used = self.elapsed_ms(now);
            if used <= main {
                return (main - used, byo);
            }
            return (0, byo.saturating_sub(used - main));
        }
        (main, byo)
    }

    pub fn handle(&mut self, cid: u64, text: &str, now: Instant) {
        self.touch(cid, now);
        let Ok(v) = serde_json::from_str::<serde_json::Value>(text) else { return };
        let Some(role) = self.clients.iter().find(|c| c.id == cid).map(|c| c.role) else { return };
        let Role::Player(me) = role else { return };
        let geti = |k: &str| v[k].as_i64();
        match v["t"].as_str().unwrap_or("") {
            "move" => {
                let (Some(f), Some(to), Some(k)) = (geti("f"), geti("to"), geti("k")) else { return };
                let want = Move { from: f as i8, to: to as u8, kind: k as u8, promote: v["p"].as_bool().unwrap_or(false) };
                self.on_move(me, want, now);
            }
            "resign" if self.status == Status::Playing => self.finish(Some(1 - me), "投了"),
            "undo_req" => {
                let mine = self.moves.iter().enumerate().any(|(i, _)| i % 2 == me as usize);
                if self.status == Status::Playing && self.undo_req.is_none() && mine {
                    self.undo_req = Some(me);
                }
            }
            "undo_ans" => {
                if let Some(r) = self.undo_req.filter(|&r| r != me) {
                    if v["ok"].as_bool() == Some(true) {
                        self.undo(r, now);
                    }
                    self.undo_req = None;
                }
            }
            "goto" if self.status == Status::Over => {
                if let Some(n) = geti("n") {
                    self.cursor = (n.max(0) as usize).min(self.moves.len());
                }
            }
            "again" if self.status == Status::Over => {
                self.again[me as usize] = true;
                if self.again == [true, true] {
                    self.seats.swap(0, 1);
                    // つないでいる画面の側(先手/後手)も入れ替える。席だけ替えると、名前は交代後・動かす駒は交代前になってしまう
                    for c in &mut self.clients {
                        if let Role::Player(p) = c.role {
                            c.role = Role::Player(1 - p);
                        }
                    }
                    self.reset_game();
                    self.status = Status::Playing;
                    self.restart_turn(now);
                }
            }
            t => {
                if !self.ext(t, me, cid, &v, now) {
                    return; // ping など。何も変わらない
                }
            }
        }
        self.broadcast(now);
    }

    fn on_move(&mut self, me: u8, want: Move, now: Instant) {
        let pos = &self.positions[self.cursor];
        match self.status {
            Status::Playing if pos.turn != me => return,
            Status::Waiting => return,
            _ => {}
        }
        if !pos.is_legal(&want) {
            return;
        }
        if self.status == Status::Over && self.moves.get(self.cursor) == Some(&want) {
            self.cursor += 1; // 感想戦: 実戦と同じ手なら、進めるだけ
            return;
        }
        self.push(want, now);
    }

    fn push(&mut self, m: Move, now: Instant) {
        let playing = self.status == Status::Playing;
        let n = self.cursor;
        self.moves.truncate(n);
        self.texts.truncate(n);
        self.gave_check.truncate(n);
        self.used.truncate(n);
        self.positions.truncate(n + 1);
        self.clocks.truncate(n + 1);
        self.evals.truncate(n + 1);
        let pos = &self.positions[n];
        let c = pos.turn as usize;
        let used = if playing { self.elapsed_ms(now) } else { 0 };
        let text = kif::move_text(pos, &m, self.moves.last().map(|p| p.to));
        let after = pos.make(&m);
        let check = after.in_check(after.turn);
        let mut clk = self.clocks[n];
        if playing && self.settings.timed() {
            clk[c] = clk[c].saturating_sub(used);
        }
        self.moves.push(m);
        self.texts.push(text);
        self.gave_check.push(check);
        self.used.push(used);
        self.clocks.push(clk);
        self.evals.push(None);
        let mover = after.turn ^ 1;
        self.positions.push(after);
        self.cursor = n + 1;
        self.draw_req = None;
        self.restart_turn(now);
        if !playing {
            return;
        }
        let last = self.positions.last().unwrap();
        if !last.has_legal_move() {
            self.finish(Some(mover), "詰み");
            return;
        }
        let first = self.positions.iter().position(|p| p == last).unwrap();
        if self.positions.iter().filter(|p| *p == last).count() >= 4 {
            let all_check = |color: usize| (first..n + 1).filter(|k| k % 2 == color).all(|k| self.gave_check[k]);
            if all_check(0) {
                self.finish(Some(1), "連続王手の千日手");
            } else if all_check(1) {
                self.finish(Some(0), "連続王手の千日手");
            } else {
                self.finish(None, "千日手");
            }
            return;
        }
        if self.moves.len() >= crate::defs::MAX_PLY {
            self.finish(None, "最大手数(持将棋)");
        }
    }

    /// 待った: requester が指す前の局面に戻す
    fn undo(&mut self, requester: u8, now: Instant) {
        let n = if self.positions.last().is_some_and(|p| p.turn == requester) { 2 } else { 1 };
        if self.moves.len() < n {
            return;
        }
        let keep = self.moves.len() - n;
        self.moves.truncate(keep);
        self.texts.truncate(keep);
        self.gave_check.truncate(keep);
        self.used.truncate(keep);
        self.positions.truncate(keep + 1);
        self.clocks.truncate(keep + 1);
        self.evals.truncate(keep + 1);
        self.cursor = keep;
        self.restart_turn(now);
    }

    pub fn finish(&mut self, winner: Option<u8>, reason: &'static str) {
        self.status = Status::Over;
        self.result = Some(GameResult { winner, reason });
        self.undo_req = None;
        self.draw_req = None;
        self.paused_since = None;
        self.record = Some(Record { texts: self.texts.clone(), used: self.used.clone() });
        self.cursor = self.moves.len();
        self.autosave_now();
    }

    /// 時間切れの判定と、席の在・不在の見直し。変化したら true
    pub fn tick(&mut self, now: Instant) -> bool {
        let changed = self.refresh_presence(now);
        if self.status == Status::Playing && self.settings.timed() && !self.paused() {
            let turn = self.positions.last().map_or(0, |p| p.turn) as usize;
            let main = self.clocks.last().map_or(0, |k| k[turn]);
            if self.elapsed_ms(now) > main + self.settings.byo_ms {
                self.finish(Some(1 - turn as u8), "時間切れ");
                self.broadcast(now);
                return true;
            }
        }
        if changed {
            self.broadcast(now);
        }
        changed
    }

    pub fn kif(&self) -> String {
        let (texts, used) = match &self.record {
            Some(r) => (r.texts.clone(), r.used.clone()),
            None => (self.texts.clone(), self.used.clone()),
        };
        let res = self.result.clone().unwrap_or(GameResult { winner: None, reason: "中断" });
        kif::to_kif(&self.started_at, [&self.name(0), &self.name(1)], &self.settings.label(), &texts, &used, res.winner, res.reason)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::Duration;
    use tokio::sync::mpsc::unbounded_channel;

    fn mv(f: i8, to: u8, kind: u8, p: bool) -> String {
        serde_json::json!({"t": "move", "f": f, "to": to, "k": kind, "p": p}).to_string()
    }
    /// 部屋を作り、ホスト(先手)と友人をつなぐ
    fn setup(main_ms: u32, byo_ms: u32) -> (Room, Instant) {
        let now = Instant::now();
        let mut r = Room::new("t".into(), Settings { main_ms, byo_ms }, 0, "host".into());
        r.live_ms = u64::MAX / 2; // 単体テストでは、時間が進んでも切断とみなさない
        let (tx1, _rx1) = unbounded_channel();
        let (tx2, _rx2) = unbounded_channel();
        r.connect(1, tx1, Some("host"), now);
        assert!(r.status == Status::Waiting);
        r.connect(2, tx2, None, now);
        assert!(r.status == Status::Playing);
        std::mem::forget(_rx1);
        std::mem::forget(_rx2);
        (r, now)
    }

    #[test]
    fn turn_order_and_illegal() {
        let (mut r, now) = setup(0, 0);
        r.handle(2, &mv(2 * 9 + 2, 3 * 9 + 2, P, false), now); // 後手が先に指そうとする → 無視
        assert_eq!(r.moves.len(), 0);
        r.handle(1, &mv(6 * 9 + 2, 5 * 9 + 2, P, false), now); // ▲７六歩
        assert_eq!(r.moves.len(), 1);
        r.handle(1, &mv(6 * 9 + 3, 5 * 9 + 3, P, false), now); // 手番でない
        assert_eq!(r.moves.len(), 1);
        r.handle(2, &mv(0, 4 * 9, P, false), now); // 不正な手
        assert_eq!(r.moves.len(), 1);
    }

    #[test]
    fn undo_flow() {
        let (mut r, now) = setup(0, 0);
        r.handle(1, &mv(6 * 9 + 2, 5 * 9 + 2, P, false), now);
        r.handle(2, &mv(2 * 9 + 6, 3 * 9 + 6, P, false), now);
        r.handle(1, "{\"t\":\"undo_req\"}", now);
        assert_eq!(r.undo_req, Some(0));
        r.handle(1, "{\"t\":\"undo_ans\",\"ok\":true}", now); // 自分で承認はできない
        assert_eq!(r.moves.len(), 2);
        r.handle(2, "{\"t\":\"undo_ans\",\"ok\":true}", now);
        assert_eq!(r.moves.len(), 0, "相手が指した後の待ったは2手戻る");
        assert_eq!(r.positions.last().unwrap().turn, 0);
    }

    #[test]
    fn resign_then_analysis_and_rematch() {
        let (mut r, now) = setup(0, 0);
        r.handle(1, &mv(6 * 9 + 2, 5 * 9 + 2, P, false), now);
        r.handle(2, &mv(2 * 9 + 6, 3 * 9 + 6, P, false), now);
        r.handle(1, "{\"t\":\"resign\"}", now);
        assert!(r.status == Status::Over);
        assert_eq!(r.result.as_ref().unwrap().winner, Some(1));
        r.handle(1, "{\"t\":\"goto\",\"n\":1}", now);
        assert_eq!(r.cursor, 1);
        // 感想戦: 2手目を別の手にすると枝分かれし、棋譜(record)は元のまま
        r.handle(2, &mv(2 * 9 + 2, 3 * 9 + 2, P, false), now);
        assert_eq!(r.moves.len(), 2);
        assert_eq!(r.record.as_ref().unwrap().texts[1], "△３四歩(33)");
        assert!(r.kif().contains("３四歩(33)"));
        r.handle(1, "{\"t\":\"again\"}", now);
        assert!(r.status == Status::Over);
        r.handle(2, "{\"t\":\"again\"}", now);
        assert!(r.status == Status::Playing && r.moves.is_empty());
        assert!(r.seats[1].as_ref().unwrap().host, "先後が入れ替わる");
        // つないでいる画面の側も入れ替わる: ホスト(クライアント1)は後手になり、先に指せない。友人(2)が先手
        r.handle(1, &mv(6 * 9 + 2, 5 * 9 + 2, P, false), now);
        assert_eq!(r.moves.len(), 0, "ホストは後手になったので、先手の手は指せない");
        r.handle(2, &mv(6 * 9 + 2, 5 * 9 + 2, P, false), now);
        assert_eq!(r.moves.len(), 1);
    }

    #[test]
    fn timeout_with_byoyomi() {
        let (mut r, now) = setup(1000, 2000);
        assert!(!r.tick(now + Duration::from_millis(2900)), "持ち時間1秒+秒読み2秒の内側");
        assert!(r.tick(now + Duration::from_millis(3100)));
        assert_eq!(r.result.as_ref().unwrap().reason, "時間切れ");
        assert_eq!(r.result.as_ref().unwrap().winner, Some(1));
    }

    #[test]
    fn time_is_consumed_then_byoyomi_resets() {
        let (mut r, now) = setup(5000, 3000);
        let t1 = now + Duration::from_millis(7000); // 持ち時間 5 秒を使い切り、秒読み 2 秒を使った
        r.handle(1, &mv(6 * 9 + 2, 5 * 9 + 2, P, false), t1);
        assert_eq!(r.clocks.last().unwrap()[0], 0);
        assert!(!r.tick(t1 + Duration::from_millis(2500)), "後手の番。後手は持ち時間が残っている");
        let (m, b) = r.clock_left(0, t1);
        assert_eq!((m, b), (0, 3000), "秒読みは指すたびに戻る");
    }

    #[test]
    fn fourfold_repetition_is_draw() {
        let (mut r, now) = setup(0, 0);
        // 先手: 飛 2八→2七(戻る) 後手: 飛 8二→8三(戻る)。歩が動かないので王手にはならない
        let a = [(7 * 9 + 7, 6 * 9 + 7, R), (9 + 1, 2 * 9 + 1, R), (6 * 9 + 7, 7 * 9 + 7, R), (2 * 9 + 1, 9 + 1, R)];
        // 2七・8三 は歩のある筋なので、まず歩を突いて筋を空ける
        r.handle(1, &mv(6 * 9 + 7, 5 * 9 + 7, P, false), now); // ▲２六歩
        r.handle(2, &mv(2 * 9 + 1, 3 * 9 + 1, P, false), now); // △８四歩
        for _ in 0..3 {
            for (i, &(f, to, k)) in a.iter().enumerate() {
                r.handle(if i % 2 == 0 { 1 } else { 2 }, &mv(f as i8, to as u8, k, false), now);
            }
        }
        assert!(r.status == Status::Over);
        assert_eq!(r.result.as_ref().unwrap().winner, None);
        assert_eq!(r.result.as_ref().unwrap().reason, "千日手");
    }

    #[test]
    fn clock_stops_while_opponent_is_disconnected() {
        let (mut r, now) = setup(60_000, 0);
        r.live_ms = 10_000;
        let t = |ms: u64| now + Duration::from_millis(ms);
        r.touch(1, t(8_000));
        r.touch(2, t(8_000));
        r.refresh_presence(t(8_000));
        assert!(!r.paused());
        // 後手(2)だけが途絶える。先手(1)は届き続ける
        r.touch(1, t(19_000));
        r.refresh_presence(t(19_000));
        assert!(r.paused(), "相手の回線が途絶えたら時計を止める");
        let before = r.clock_left(0, t(19_500)).0;
        r.touch(1, t(40_000));
        r.refresh_presence(t(40_000));
        assert_eq!(r.clock_left(0, t(40_000)).0, before, "止めている間は進まない");
        // 戻ったら再開
        r.touch(2, t(41_000));
        r.touch(1, t(41_000));
        r.refresh_presence(t(41_000));
        assert!(!r.paused());
        assert!(r.clock_left(0, t(42_000)).0 < r.clock_left(0, t(41_000)).0);
    }

    #[test]
    fn declare_and_draw_and_chat_and_name() {
        let (mut r, now) = setup(0, 0);
        r.handle(1, "{\"t\":\"declare\"}", now);
        assert!(r.status == Status::Playing, "初形では宣言できない");
        r.handle(1, "{\"t\":\"chat\",\"text\":\"  よろしく\\n \"}", now);
        assert_eq!(r.chat[0].1, "よろしく");
        r.handle(2, "{\"t\":\"name\",\"name\":\"たろう\"}", now);
        assert_eq!(r.name(1), "たろう");
        r.handle(1, "{\"t\":\"draw_req\"}", now);
        r.handle(1, "{\"t\":\"draw_ans\",\"ok\":true}", now); // 自分では承認できない
        assert!(r.status == Status::Playing);
        r.handle(2, "{\"t\":\"draw_ans\",\"ok\":true}", now);
        assert!(r.status == Status::Over);
        assert_eq!(r.result.as_ref().unwrap().reason, "引き分け合意");
        assert!(r.kif().contains("たろう") && r.kif().contains("持将棋"));
    }

    #[test]
    fn resume_from_kif_restores_position_and_clocks() {
        let kif = include_str!("../saved_games/2026-12-22_1316_友人先手_35手.kif");
        let p = crate::kifparse::parse(kif).expect("棋譜が読める");
        assert_eq!(p.moves.len(), 35);
        let now = Instant::now();
        let mut r = Room::new("t".into(), Settings { main_ms: 300_000, byo_ms: 30_000 }, 1, "host".into());
        r.resume(p, 34);
        assert!(r.status == Status::Waiting && r.moves.len() == 34 && r.cursor == 34);
        // 先手(友人)は 5:08 使って持ち時間を使い切り、後手(ホスト)は 3:29 使った
        assert_eq!(r.clocks[34][0], 0);
        assert_eq!(r.clocks[34][1], 300_000 - 209_000);
        let (tx1, rx1) = unbounded_channel();
        let (tx2, rx2) = unbounded_channel();
        r.connect(1, tx1, Some("host"), now);
        r.connect(2, tx2, None, now);
        std::mem::forget(rx1);
        std::mem::forget(rx2);
        assert!(r.status == Status::Waiting, "2人そろっても、ホストが始めるまでは待機のまま");
        r.tick(now + Duration::from_secs(120));
        assert!(r.status == Status::Waiting && r.result.is_none(), "待機中は時間切れにならない");
        r.handle(2, "{\"t\":\"go\"}", now); // 友人は始められない
        assert!(r.status == Status::Waiting);
        r.handle(1, "{\"t\":\"go\"}", now);
        assert!(r.status == Status::Playing);
        assert_eq!(r.positions.last().unwrap().turn, 0, "34手目の後は先手(友人)の番");
        assert_eq!(r.name(0), "友人");
        assert_eq!(r.clock_left(0, now), (0, 30_000), "友人は秒読み30秒から");
        // 友人が35手目(同桂)を指して続けられる
        let m = r.positions.last().unwrap().legal_moves().into_iter().find(|m| m.from == 6 * 9 + 2 && m.to == 4 * 9 + 3).expect("同桂");
        r.handle(2, &mv(m.from, m.to, m.kind, m.promote), now + Duration::from_millis(12_000));
        assert_eq!(r.moves.len(), 35);
    }
}
