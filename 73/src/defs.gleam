//// 数値・名前の定義。調整で変わるものはここだけ。
//// セリフの文面は static/defs/lines.json(ユーザーが自分で書く)。

/// 許可が切れたあと、入れない時間(分)
pub const lockout_minutes = 30

/// ゲートで選べる許可の分数
pub const choices = [5, 10, 15, 30]

/// 1分が何ミリ秒か。開発時は storage の dev で 1000(1分=1秒)などに差し替える
pub const minute_ms = 60_000

/// 横取りするドメイン(サブドメインも含む)。開発時は storage の dev で差し替える
pub const domains = ["x.com", "twitter.com"]

/// 横取りの先(拡張の中のページ)
pub const gate_page = "gate.html"

/// 横取りルールの id(動的ルールは1本だけ)
pub const rule_id = 1

/// ゲートの娘。髪・服は決定済み(白髪 / カーディガン)。表情はアクセスごとにランダム
pub const girl_hair = "white"

pub const girl_outfit = "cardigan"

pub const girl_pose = "stand"

/// art/dotp_defs.js の FACES のキー(ジト目・あくび・にこ)
pub const faces = ["jito", "yawn", "smile"]

/// 振り返りの最大文字数
pub const reflection_limit = 4000

/// 目的と分数の記録を何件まで残すか
pub const log_limit = 500
