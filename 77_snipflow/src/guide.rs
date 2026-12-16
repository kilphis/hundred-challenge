//! タイピングの核(窓に依存しない)。
//! 画面に「打つキー列」が出ていて、1打ずつ判定する。合っていれば進む、違えばミス(進まない・エディタにも入らない)。
//! 競うのは速さ(打鍵/分)・正確さ・途切れなさ(コンボ)。「正解を探す」クイズではない。
use crate::editor::Key;
use crate::keys;

#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Hit {
    /// 合っていて、まだ続きがある
    Ok,
    /// 合っていて、これで打ち終わった
    Done,
    /// 違うキー(進まない)
    Miss,
}

/// 1行ぶんのお題のキー列と、いまどこまで打ったか。
#[derive(Clone)]
pub struct Guide {
    pub keys: Vec<Key>,
    pub pos: usize,
    /// 直近の打ち間違い(押したキー)。次に正しく打つまで、画面で赤く光らせる
    pub wrong: Option<Key>,
}

impl Guide {
    pub fn new(script: &str) -> Guide {
        Guide { keys: keys::parse(script), pos: 0, wrong: None }
    }
    pub fn next(&self) -> Option<Key> {
        self.keys.get(self.pos).copied()
    }
    pub fn done(&self) -> bool {
        self.pos >= self.keys.len()
    }
    pub fn press(&mut self, k: Key) -> Hit {
        if self.next() == Some(k) {
            self.pos += 1;
            self.wrong = None;
            if self.done() {
                Hit::Done
            } else {
                Hit::Ok
            }
        } else {
            self.wrong = Some(k);
            Hit::Miss
        }
    }
}

/// 打鍵の成績(ページ全体・ラウンド全体で積む)。
#[derive(Clone, Copy, Default)]
pub struct Score {
    pub ok: u32,
    pub miss: u32,
    pub combo: u32,
    pub best: u32,
}

impl Score {
    pub fn hit(&mut self) {
        self.ok += 1;
        self.combo += 1;
        self.best = self.best.max(self.combo);
    }
    pub fn miss(&mut self) {
        self.miss += 1;
        self.combo = 0;
    }
    /// 正確さ(%)。まだ打っていなければ 100
    pub fn accuracy(&self) -> f32 {
        let all = self.ok + self.miss;
        if all == 0 {
            100.0
        } else {
            100.0 * self.ok as f32 / all as f32
        }
    }
    /// 1分あたりの正しい打鍵数
    pub fn kpm(&self, secs: f32) -> f32 {
        if secs < 0.5 {
            0.0
        } else {
            self.ok as f32 * 60.0 / secs
        }
    }
}

/// 成績のランク。速さと正確さの両方が要る(速くても荒いと上がらない)。
pub fn rank(accuracy: f32, kpm: f32) -> &'static str {
    if accuracy >= 98.0 && kpm >= 200.0 {
        "S"
    } else if accuracy >= 95.0 && kpm >= 140.0 {
        "A"
    } else if accuracy >= 90.0 && kpm >= 90.0 {
        "B"
    } else {
        "C"
    }
}

/// キーキャップに書く文字
pub fn cap(k: Key) -> String {
    match k {
        Key::Char(' ') => "␣".into(),
        Key::Char(c) => c.to_string(),
        Key::Tab => "TAB".into(),
        Key::Back => "⌫".into(),
        Key::Left => "←".into(),
        Key::Right => "→".into(),
        Key::Home => "Home".into(),
        Key::End => "End".into(),
        Key::Undo => "⌘Z".into(),
    }
}

/// 文字ではなくカーソルや取り消しのキーか(画面で色を変える)
pub fn is_move(k: Key) -> bool {
    matches!(k, Key::Left | Key::Right | Key::Home | Key::End | Key::Undo | Key::Back)
}
