//! 調整で変わる数値
pub const DEFAULT_PORT: u16 = 8088;
/// 誰もつないでいない部屋を片づけるまでの秒数
pub const ROOM_IDLE_SECS: u64 = 2 * 3600;
/// 同時に持てる部屋の数
pub const MAX_ROOMS: usize = 30;
/// 持ち時間の上限(分)・秒読みの上限(秒)
pub const MAX_MAIN_MIN: u32 = 180;
pub const MAX_BYO_SEC: u32 = 600;
/// 最大手数。超えたら持将棋(引き分け)
pub const MAX_PLY: usize = 256;
/// 名前・チャット1件の最大文字数、残すチャットの件数
pub const NAME_MAX: usize = 12;
pub const CHAT_MAX: usize = 40;
pub const CHAT_KEEP: usize = 60;
/// 読み込める棋譜の大きさ(バイト)
pub const KIF_MAX_BYTES: usize = 300_000;
/// 対局が終わったとき棋譜を自動で保存する場所
pub const GAMES_DIR: &str = "games";
/// 内蔵エンジンの読みの深さと、1回の探索で数える局面数の上限
pub const EVAL_DEPTH: i32 = 3;
pub const EVAL_NODES: u64 = 40_000;
pub const CAND_DEPTH: i32 = 3;
pub const CAND_NODES: u64 = 150_000;
/// この時間(ミリ秒)何も届かない席は「切断中」とみなし、持ち時間の時計を止める
pub const LIVE_MS: u64 = 10_000;
