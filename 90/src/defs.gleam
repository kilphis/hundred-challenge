//// 調整で変わる数値(サーバー側)。仕組みのコードに数字を書かない。

/// 部屋の定員(選手)と、観戦者を含めた人数の上限
pub const max_players = 16

pub const max_people = 48

/// 同時に持てる部屋の数
pub const max_rooms = 20

/// 誰も居ない部屋を片づけるまで(ms)
pub const room_idle_ms = 7_200_000

pub const name_max = 8

/// 部屋を見回す間隔(ms)。締切・切断・ボットはここで動く
pub const tick_ms = 400

/// この時間なにも届かない人は「切断中」(ms)。画面は5秒ごとに hb を送る
pub const away_ms = 12_000

/// 切断してから不戦敗になるまで待つ時間(ms)
pub const away_wait_ms = 60_000

// ---- じゃんけん ----
/// 1回の出し直しの制限時間(ms)
pub const move_ms = 12_000

/// 先に取る勝ち数(あいこは数えない)
pub const wins_needed = 1

/// あいこが続いたらコインで決める回数
pub const draw_cap = 8

/// 何も選ばずに時間切れ(おまかせ)になれる連続回数。超えると不戦敗
pub const auto_max = 2

/// 手を公開したあと、結果を見せるために次へ進まない時間(ms)
pub const reveal_hold_ms = 2_600

// ---- 進行の間(演出を見る時間) ----
/// 組み合わせを決めてから最初のラウンドが始まるまで(ms)
pub const draw_hold_ms = 4_200

/// ラウンドの最後の試合が終わってから次のラウンドが始まるまで(ms)
pub const round_hold_ms = 3_800

// ---- ボット ----
pub const bot_min_ms = 1_200

pub const bot_max_ms = 5_500

pub const bot_names = [
  "ぽん", "ちょき", "ぐう", "ぱあ", "もち", "たま", "ふく", "こま", "まる", "ひよ",
  "ねこ", "きつね", "たぬき", "うさぎ",
]

// ---- メイクテン(画面側 web/defs.js の D.make10 と同じ値) ----
/// 作る数
pub const m10_target = 10

/// 配る数の範囲(1〜9)と枚数
pub const m10_low = 1

pub const m10_high = 9

pub const m10_count = 4

/// 1問の制限時間(ms)
pub const m10_move_ms = 45_000

/// 先に取る問題数 = HP。相手に当てた数が HP に達すると勝ち(HP 2 = 2先取)
pub const m10_need = 2

/// 連続でこの回数、時間切れが続いたらコインで決める
pub const m10_timeout_cap = 2

/// 解けたあと、式を見せるために次へ進まない時間(ms)
pub const m10_reveal_hold_ms = 3_500

/// ボットが1問を解き終えるまでの幅(ms)。3回の合体に段階的に分ける
pub const m10_bot_min_ms = 12_000

pub const m10_bot_max_ms = 30_000

/// 解ける問題が出るまで引き直す上限。尽きたら m10_fallback
pub const m10_retry = 100

pub const m10_fallback = [1, 2, 3, 4]

// ---- メイクテンの難易度(解の数の段階。tools/gen_tiers.mjs と同じ値) ----
/// 段階の数: 0=易 1=中 2=難
pub const m10_tiers = 3

/// 解の数がこれ以下なら難(2)
pub const m10_tier_hard_max = 6

/// 解の数がこれ以上なら易(0)。その間は中(1)
pub const m10_tier_easy_min = 22
