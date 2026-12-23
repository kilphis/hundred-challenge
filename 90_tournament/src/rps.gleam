//// じゃんけん(最初の対戦部品)。手は決定するまで誰にも見せない。公開は両者の決定か締切の瞬間。
//// 入力: {"op":"pick","hand":"rock|scissors|paper"} で選び、{"op":"lock"} で確定する。

import defs
import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/json
import gleam/option.{type Option, None, Some}
import minigame.{type Step, Cue, Outcome, Step}
import rng

pub type Hand {
  Rock
  Scissors
  Paper
}

pub type Phase {
  Choosing
  Reveal
}

pub type Round {
  Round(n: Int, a: Hand, b: Hand, result: String, byauto: #(Bool, Bool))
}

pub type State {
  State(
    phase: Phase,
    n: Int,
    need: Int,
    move_ms: Int,
    wins: #(Int, Int),
    draws: Int,
    sel: #(Option(Hand), Option(Hand)),
    locked: #(Bool, Bool),
    autos: #(Int, Int),
    /// Choosing のときは締切、Reveal のときは結果を見せ終わる時刻(ms)
    until: Int,
    paused: Bool,
    remaining: Int,
    started: Int,
    shown: Option(Round),
    decided: Option(minigame.Outcome),
    log: List(Round),
    rng: Int,
  )
}

pub fn init(seed: Int, now: Int) -> State {
  State(
    phase: Choosing,
    n: 1,
    need: defs.wins_needed,
    move_ms: defs.move_ms,
    wins: #(0, 0),
    draws: 0,
    sel: #(None, None),
    locked: #(False, False),
    autos: #(0, 0),
    until: now + defs.move_ms,
    paused: False,
    remaining: 0,
    started: now,
    shown: None,
    decided: None,
    log: [],
    rng: seed,
  )
}

pub fn hand_name(h: Hand) -> String {
  case h {
    Rock -> "rock"
    Scissors -> "scissors"
    Paper -> "paper"
  }
}

fn hand_of(s: String) -> Result(Hand, Nil) {
  case s {
    "rock" -> Ok(Rock)
    "scissors" -> Ok(Scissors)
    "paper" -> Ok(Paper)
    _ -> Error(Nil)
  }
}

fn beats(x: Hand, y: Hand) -> Bool {
  case x, y {
    Rock, Scissors | Scissors, Paper | Paper, Rock -> True
    _, _ -> False
  }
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
  Pick(Hand, Int)
  Lock(Int)
}

fn op_decoder() -> decode.Decoder(Op) {
  use op <- decode.field("op", decode.string)
  use n <- decode.optional_field("n", 0, decode.int)
  case op {
    "lock" -> decode.success(Lock(n))
    _ -> {
      use hand <- decode.optional_field("hand", "", decode.string)
      case hand_of(hand) {
        Ok(h) -> decode.success(Pick(h, n))
        Error(_) -> decode.failure(Lock(0), "hand")
      }
    }
  }
}

fn stale(s: State, n: Int) -> Bool {
  n != 0 && n != s.n
}

/// 入力を検証して反映する。不正な入力・確定後の変更・公開中・古い n の入力は黙って無視する
pub fn input(s: State, side: Int, data: Dynamic, now: Int) -> Step(State) {
  case s.phase, s.paused, get(s.locked, side) {
    Choosing, False, False ->
      case decode.run(data, op_decoder()) {
        Ok(Pick(h, n)) ->
          case stale(s, n) {
            True -> nothing(s)
            False -> nothing(State(..s, sel: put(s.sel, side, Some(h))))
          }
        Ok(Lock(n)) ->
          case get(s.sel, side), stale(s, n) {
            Some(_), False -> {
              let s2 = State(..s, locked: put(s.locked, side, True), autos: put(s.autos, side, 0))
              case s2.locked.0 && s2.locked.1 {
                True -> resolve(s2, now)
                False -> nothing(s2)
              }
            }
            _, _ -> nothing(s)
          }
        Error(_) -> nothing(s)
      }
    _, _, _ -> nothing(s)
  }
}

/// ボットの1手(選んで確定)。人と同じ入力口を通る
pub fn bot_move(s: State, side: Int, now: Int) -> Step(State) {
  case s.phase, s.paused, get(s.locked, side) {
    Choosing, False, False -> {
      let #(k, r2) = rng.below(s.rng, 3)
      let h = case k {
        0 -> Rock
        1 -> Scissors
        _ -> Paper
      }
      let s2 = State(..s, rng: r2, sel: put(s.sel, side, Some(h)), locked: put(s.locked, side, True), autos: put(s.autos, side, 0))
      case s2.locked.0 && s2.locked.1 {
        True -> resolve(s2, now)
        False -> nothing(s2)
      }
    }
    _, _, _ -> nothing(s)
  }
}

fn random_hand(r: Int) -> #(Hand, Int) {
  let #(k, r2) = rng.below(r, 3)
  let h = case k {
    0 -> Rock
    1 -> Scissors
    _ -> Paper
  }
  #(h, r2)
}

/// 手を公開して勝敗を決める。未決定の側は、選んである手があればそれ、無ければおまかせ(ランダム)
fn resolve(s: State, now: Int) -> Step(State) {
  let #(ha, auto_a, r1) = case s.sel.0 {
    Some(h) -> #(h, False, s.rng)
    None -> {
      let #(h, r) = random_hand(s.rng)
      #(h, True, r)
    }
  }
  let #(hb, auto_b, r2) = case s.sel.1 {
    Some(h) -> #(h, False, r1)
    None -> {
      let #(h, r) = random_hand(r1)
      #(h, True, r)
    }
  }
  let autos = #(
    case auto_a {
      True -> s.autos.0 + 1
      False -> 0
    },
    case auto_b {
      True -> s.autos.1 + 1
      False -> 0
    },
  )
  case autos.0 > defs.auto_max, autos.1 > defs.auto_max {
    True, _ -> forfeit(State(..s, rng: r2), 1, now)
    _, True -> forfeit(State(..s, rng: r2), 0, now)
    _, _ -> {
      let result = case ha == hb, beats(ha, hb) {
        True, _ -> "draw"
        _, True -> "a"
        _, False -> "b"
      }
      let rec = Round(s.n, ha, hb, result, #(auto_a, auto_b))
      let wins = case result {
        "a" -> #(s.wins.0 + 1, s.wins.1)
        "b" -> #(s.wins.0, s.wins.1 + 1)
        _ -> s.wins
      }
      let draws = case result {
        "draw" -> s.draws + 1
        _ -> 0
      }
      let #(decided, r3) = case wins.0 >= s.need, wins.1 >= s.need, draws >= defs.draw_cap {
        True, _, _ -> #(Some(Outcome(0, "played", wins)), r2)
        _, True, _ -> #(Some(Outcome(1, "played", wins)), r2)
        _, _, True -> {
          let #(k, r) = rng.below(r2, 2)
          #(Some(Outcome(k, "coin", wins)), r)
        }
        _, _, _ -> #(None, r2)
      }
      let s2 =
        State(
          ..s,
          phase: Reveal,
          wins: wins,
          draws: draws,
          autos: autos,
          until: now + defs.reveal_hold_ms,
          shown: Some(rec),
          decided: decided,
          log: [rec, ..s.log],
          rng: r3,
        )
      let cue =
        Cue("reveal", [
          #("n", json.int(s.n)),
          #("hands", json.array([hand_name(ha), hand_name(hb)], json.string)),
          #("result", json.string(result)),
          #("auto", json.array([auto_a, auto_b], json.bool)),
        ])
      Step(s2, [cue], None)
    }
  }
}

fn forfeit(s: State, winner: Int, _now: Int) -> Step(State) {
  Step(s, [], Some(Outcome(winner, "forfeit", s.wins)))
}

/// 時間の経過。締切で公開、公開のあとは次の出し直しへ(または結果を返す)
pub fn tick(s: State, now: Int) -> Step(State) {
  case s.paused, s.phase {
    True, _ -> nothing(s)
    False, Choosing ->
      case now >= s.until {
        True -> resolve(s, now)
        False -> nothing(s)
      }
    False, Reveal ->
      case now >= s.until {
        False -> nothing(s)
        True ->
          case s.decided {
            Some(o) -> Step(s, [], Some(o))
            None ->
              nothing(
                State(
                  ..s,
                  phase: Choosing,
                  n: s.n + 1,
                  sel: #(None, None),
                  locked: #(False, False),
                  until: now + s.move_ms,
                  started: now,
                  shown: None,
                ),
              )
          }
      }
  }
}

/// 切断で止める・再開する。残り時間を保存して、戻ったら続きから数える
pub fn pause(s: State, on: Bool, now: Int) -> State {
  case on, s.paused {
    True, False -> State(..s, paused: True, remaining: int_max0(s.until - now))
    False, True -> State(..s, paused: False, until: now + s.remaining)
    _, _ -> s
  }
}

fn int_max0(x: Int) -> Int {
  case x < 0 {
    True -> 0
    False -> x
  }
}
