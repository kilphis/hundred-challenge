//// メイクテン(2つ目の対戦部品)。同じ難易度の段階で、2人に別々の4つの数を配る。
//// 先に自分の問題で 10 を作った方の 10 が相手へ飛び、相手の HP が1減る(HP = need - 相手の勝ち数)。
//// 入力: {"op":"steps","n":1,"steps":[{"a":0,"o":"+","b":1},…]}(自分の合体の記録を丸ごと。冪等)
////       {"op":"pass","n":1}(その問題を自分だけ降りる)
//// 答え(answer)は公開(Reveal)まで状態の外へ出さない。出口は make10_view だけ。
//// 相手のいまの玉(合体後の札)は見える(問題が別なので、覗き見で得にならない)。

import defs
import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import make10_logic.{type Merge, Merge}
import make10_tier
import minigame.{type Step, Cue, Outcome, Step}
import rng

pub type Phase {
  Playing
  Reveal
}

/// 終わった1問。result は "a" | "b" | "timeout"。
/// exprs は [a側, b側] の式: 解けたときは勝者の式(2つとも同じ)、時間切れは各自の問題の答えの一例
pub type Round {
  Round(
    n: Int,
    tier: Int,
    nums: #(List(Int), List(Int)),
    result: String,
    exprs: #(String, String),
  )
}

pub type State {
  State(
    phase: Phase,
    n: Int,
    need: Int,
    move_ms: Int,
    /// 難易度の段階(0易 1中 2難)。2人の問題は同じ段階
    tier: Int,
    /// [a側, b側] の問題と答え(別々)
    nums: #(List(Int), List(Int)),
    answer: #(List(Merge), List(Merge)),
    merges: #(List(Merge), List(Merge)),
    passed: #(Bool, Bool),
    wins: #(Int, Int),
    timeouts: Int,
    /// Playing のときは締切、Reveal のときは式を見せ終わる時刻(ms)
    until: Int,
    paused: Bool,
    remaining: Int,
    paused_at: Int,
    /// ボットの基準時刻(いまの問題が始まった時刻)。pause のぶん後ろへずれる
    started: Int,
    shown: Option(Round),
    decided: Option(minigame.Outcome),
    log: List(Round),
    rng: Int,
  )
}

pub fn init(seed: Int, now: Int) -> State {
  let d = make10_tier.new_round(seed)
  State(
    phase: Playing,
    n: 1,
    need: defs.m10_need,
    move_ms: defs.m10_move_ms,
    tier: d.tier,
    nums: d.nums,
    answer: d.answer,
    merges: #([], []),
    passed: #(False, False),
    wins: #(0, 0),
    timeouts: 0,
    until: now + defs.m10_move_ms,
    paused: False,
    remaining: 0,
    paused_at: 0,
    started: now,
    shown: None,
    decided: None,
    log: [],
    rng: d.seed,
  )
}

/// 残り HP [a, b] = need - 相手の勝ち数
pub fn hp(s: State) -> #(Int, Int) {
  #(s.need - s.wins.1, s.need - s.wins.0)
}

pub fn get(t: #(a, a), side: Int) -> a {
  case side {
    0 -> t.0
    _ -> t.1
  }
}

fn put(t: #(a, a), side: Int, v: a) -> #(a, a) {
  case side {
    0 -> #(v, t.1)
    _ -> #(t.0, v)
  }
}

fn nothing(s: State) -> Step(State) {
  Step(s, [], None)
}

type Op {
  Steps(n: Int, ms: List(Merge))
  Pass(n: Int)
}

fn merge_decoder() -> decode.Decoder(Merge) {
  use a <- decode.field("a", decode.int)
  use o <- decode.field("o", decode.string)
  use b <- decode.field("b", decode.int)
  decode.success(Merge(a, o, b))
}

fn op_decoder() -> decode.Decoder(Op) {
  use op <- decode.field("op", decode.string)
  use n <- decode.optional_field("n", 0, decode.int)
  case op {
    "steps" -> {
      use ms <- decode.field("steps", decode.list(merge_decoder()))
      decode.success(Steps(n, ms))
    }
    "pass" -> decode.success(Pass(n))
    _ -> decode.failure(Pass(0), "op")
  }
}

fn stale(s: State, n: Int) -> Bool {
  n != 0 && n != s.n
}

/// 入力を検証して反映する。不正・古い n・公開中・paused・pass 済みは黙って無視する
pub fn input(s: State, side: Int, data: Dynamic, now: Int) -> Step(State) {
  case s.phase, s.paused, get(s.passed, side) {
    Playing, False, False ->
      case decode.run(data, op_decoder()) {
        Ok(Steps(n, ms)) ->
          case stale(s, n) {
            True -> nothing(s)
            False -> accept(s, side, ms, now)
          }
        Ok(Pass(n)) ->
          case stale(s, n) {
            True -> nothing(s)
            False -> {
              let s2 = State(..s, passed: put(s.passed, side, True))
              case s2.passed.0 && s2.passed.1 {
                True -> timeout_round(s2, now)
                False -> nothing(s2)
              }
            }
          }
        Error(_) -> nothing(s)
      }
    _, _, _ -> nothing(s)
  }
}

/// 合体の記録を検証して置き換える。3個で 10 になれば、その問題を取る
fn accept(s: State, side: Int, ms: List(Merge), now: Int) -> Step(State) {
  case make10_logic.replay(get(s.nums, side), ms) {
    Error(_) -> nothing(s)
    Ok(cards) -> {
      let s2 = State(..s, merges: put(s.merges, side, ms))
      case list.length(ms) == defs.m10_count - 1 && make10_logic.is_ten(cards) {
        True -> resolve(s2, side, now)
        False -> nothing(s2)
      }
    }
  }
}

/// ボットの1手: 答えの先頭から「いまの数+1」個の合体を送る。人と同じ受け口 accept を通る
pub fn bot_move(s: State, side: Int, now: Int) -> Step(State) {
  case s.phase, s.paused, get(s.passed, side) {
    Playing, False, False -> {
      let k = list.length(get(s.merges, side)) + 1
      accept(s, side, list.take(get(s.answer, side), k), now)
    }
    _, _, _ -> nothing(s)
  }
}

fn reveal_cue(s: State, rec: Round) -> minigame.Cue {
  Cue("reveal", [
    #("n", json.int(s.n)),
    #("game", json.string("make10")),
    #("result", json.string(rec.result)),
    #("expr", json.string(rec.exprs.0)),
    #("hp", json.preprocessed_array([json.int(hp(s).0), json.int(hp(s).1)])),
    #("tier", json.int(s.tier)),
  ])
}

/// side がその問題を取った。式を公開し、need に達したら試合の結果を持つ
fn resolve(s: State, side: Int, now: Int) -> Step(State) {
  let wins = case side {
    0 -> #(s.wins.0 + 1, s.wins.1)
    _ -> #(s.wins.0, s.wins.1 + 1)
  }
  let who = case side {
    0 -> "a"
    _ -> "b"
  }
  let text = make10_logic.expr(get(s.nums, side), get(s.merges, side))
  let rec = Round(s.n, s.tier, s.nums, who, #(text, text))
  let decided = case wins.0 >= s.need, wins.1 >= s.need {
    True, _ -> Some(Outcome(0, "played", wins))
    _, True -> Some(Outcome(1, "played", wins))
    _, _ -> None
  }
  let s2 = reveal(State(..s, wins: wins, timeouts: 0, decided: decided), rec, now)
  Step(s2, [reveal_cue(s2, rec)], None)
}

/// どちらも解けなかった。答えの例を見せ、連続 m10_timeout_cap 回ならコインで決める
fn timeout_round(s: State, now: Int) -> Step(State) {
  let rec =
    Round(s.n, s.tier, s.nums, "timeout", #(
      make10_logic.expr(s.nums.0, s.answer.0),
      make10_logic.expr(s.nums.1, s.answer.1),
    ))
  let timeouts = s.timeouts + 1
  let #(decided, r2) = case timeouts >= defs.m10_timeout_cap {
    True -> {
      let #(k, r) = rng.below(s.rng, 2)
      #(Some(Outcome(k, "coin", s.wins)), r)
    }
    False -> #(None, s.rng)
  }
  let s2 = reveal(State(..s, timeouts: timeouts, decided: decided, rng: r2), rec, now)
  Step(s2, [reveal_cue(s2, rec)], None)
}

fn reveal(s: State, rec: Round, now: Int) -> State {
  State(
    ..s,
    phase: Reveal,
    until: now + defs.m10_reveal_hold_ms,
    shown: Some(rec),
    log: [rec, ..s.log],
  )
}

/// 時間の経過。締切で時間切れ、公開のあとは次の問題へ(または試合の結果を返す)
pub fn tick(s: State, now: Int) -> Step(State) {
  case s.paused, s.phase, now >= s.until {
    False, Playing, True -> timeout_round(s, now)
    False, Reveal, True ->
      case s.decided {
        Some(o) -> Step(s, [], Some(o))
        None -> {
          let d = make10_tier.new_round(s.rng)
          nothing(
            State(
              ..s,
              phase: Playing,
              n: s.n + 1,
              tier: d.tier,
              nums: d.nums,
              answer: d.answer,
              merges: #([], []),
              passed: #(False, False),
              until: now + s.move_ms,
              started: now,
              shown: None,
              rng: d.seed,
            ),
          )
        }
      }
    _, _, _ -> nothing(s)
  }
}

/// 切断で止める・再開する。残り時間を保存し、戻ったら続きから数える。ボットの基準も止めたぶん後ろへずらす
pub fn pause(s: State, on: Bool, now: Int) -> State {
  case on, s.paused {
    True, False ->
      State(..s, paused: True, remaining: int_max0(s.until - now), paused_at: now)
    False, True ->
      State(..s, paused: False, until: now + s.remaining, started: s.started + int_max0(now - s.paused_at))
    _, _ -> s
  }
}

fn int_max0(x: Int) -> Int {
  case x < 0 {
    True -> 0
    False -> x
  }
}
