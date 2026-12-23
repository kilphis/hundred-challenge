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
pub const away_ms = 8_000

/// 切断と分かってから不戦敗になるまで待つ時間(ms)。切れてから合計 away_ms + away_wait_ms(約15秒)で不戦敗。
/// 試合の開始時にすでに切断中の選手は、待たずに不戦敗
pub const away_wait_ms = 7_000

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

// ---- 単語クイズ(画面側は view から読む。値の二重持ちはしない) ----
/// 先に取る点(3問先取)
pub const wq_need = 3

/// 1問の制限時間(ms)。和→英・英→和。出題形式の予告帯(wq_intro_ms)が消えてから数える
pub const wq_move_ms = 12_000

/// 定義→英の制限時間(ms)。定義文を読む時間があるので長い
pub const wq_move_def_ms = 20_000

/// 問題の最初に出題形式を告げる帯の長さ(ms)。この間は両者とも答えられない
pub const wq_intro_ms = 1_600

/// 正解が出たあと、答えを見せるために次へ進まない時間(ms)
pub const wq_reveal_hold_ms = 2_000

/// 点なし(両者お手つき・時間切れ)がこの回数連続したらコインで決める
pub const wq_void_cap = 3

/// 選択肢の数
pub const wq_choices = 4

/// 出題の形式(混ぜる)。en2ja=英→和 ja2en=和→英 def2en=定義→英
pub const wq_forms = ["en2ja", "ja2en", "def2en"]

/// ロビーで選ぶ「出題形式」の値と表示名。mix=混ぜる(wq_forms の全部)。先頭が既定
pub const wq_form_choices = [
  #("mix", "混ぜる"),
  #("en2ja", "英→和"),
  #("ja2en", "和→英"),
  #("def2en", "定義→英"),
]

/// 選択肢に使える帳の最小の語数
pub const wq_min_words = 6

/// ボットが答えるまでの幅(ms)と正答率(%)
pub const wq_bot_min_ms = 2_500

pub const wq_bot_max_ms = 9_000

/// 定義→英でボットが答えるまでの幅(ms)。読む時間の分だけ後ろへずらす
pub const wq_bot_def_min_ms = 4_000

pub const wq_bot_def_max_ms = 14_000

pub const wq_bot_acc_pct = 70

/// 待ち時間の単語学習で、1回の要求に返すカードの枚数
pub const study_cards = 5

/// 定義の問題で、答えの語を伏せる記号
pub const wq_blank = "＿＿"
