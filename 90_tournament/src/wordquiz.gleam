//// 単語クイズ(第3の対戦部品)。同じ問題・同じ4択が2人に出て、先に正解を押した方が1点(早押し)。
//// お手つき(不正解)はその問題だけ自分をロック。両者ロック・時間切れは点なしで次の問題。3点先取。
//// 入力: {"op":"pick","n":1,"i":2}。答えと語の情報は公開(Reveal)のあとだけ view に載る。

import deck.{type Deck, type Word}
import defs
import gleam/dict
import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import minigame.{type BotPlan, type Ctx, type Step, BotPlan, Cue, Outcome, Step, get, int_max0, nothing, put}
import quiz.{type Pair, type Question}
import rng

pub type Phase {
  Playing
  Reveal
}

/// 1問の記録。result は "a" | "b" | "timeout"(点なし)。ms は取った側のかかった時間
pub type Round {
  Round(n: Int, form: String, word: Word, result: String, ms: Option(Int), foul: #(Bool, Bool))
}

pub type State {
  State(
    phase: Phase,
    n: Int,
    need: Int,
    move_ms: Int,
    deck: Deck,
    /// この試合の窓(全体)と、これから読む残り・出した語
    window: List(Pair),
    rest: List(Pair),
    used: List(String),
    q: Question,
    foul: #(Bool, Bool),
    mine: #(Option(Int), Option(Int)),
    wins: #(Int, Int),
    voids: Int,
    /// Playing のときは締切、Reveal のときは答えを見せ終わる時刻(ms)
    until: Int,
    paused: Bool,
    remaining: Int,
    paused_at: Int,
    started: Int,
    shown: Option(Round),
    decided: Option(minigame.Outcome),
    log: List(Round),
    rng: Int,
  )
}

pub fn init(ctx: Ctx) -> State {
  let d = case dict.get(ctx.opts, "deck") {
    Ok(id) -> deck.find(id)
    Error(_) -> deck.find("")
  }
  let need = defs.wq_need
  let forms = quiz.forms_for(d, result.unwrap(dict.get(ctx.opts, "form"), "mix"))
  let window = quiz.window(quiz.bag(d, forms, ctx.tseed), ctx.slot, 2 * need - 1)
  let assert Ok(#(pair, rest, used)) = quiz.next(window, window, [])
  let #(q, r2) = quiz.make(d, pair, ctx.seed)
  State(
    phase: Playing,
    n: 1,
    need: need,
    move_ms: quiz.move_ms(q.form),
    deck: d,
    window: window,
    rest: rest,
    used: used,
    q: q,
    foul: #(False, False),
    mine: #(None, None),
    wins: #(0, 0),
    voids: 0,
    until: ctx.now + defs.wq_intro_ms + quiz.move_ms(q.form),
    paused: False,
    remaining: 0,
    paused_at: 0,
    started: ctx.now + defs.wq_intro_ms,
    shown: None,
    decided: None,
    log: [],
    rng: r2,
  )
}

type Pick {
  Pick(n: Int, i: Int)
}

fn pick_decoder() -> decode.Decoder(Pick) {
  use op <- decode.field("op", decode.string)
  use n <- decode.optional_field("n", 0, decode.int)
  use i <- decode.field("i", decode.int)
  case op {
    "pick" -> decode.success(Pick(n, i))
    _ -> decode.failure(Pick(0, -1), "op")
  }
}

fn stale(s: State, n: Int) -> Bool {
  n != 0 && n != s.n
}

/// 入力を検証して反映する。公開中・切断中・古い n・範囲外・ロック中は黙って無視する
pub fn input(s: State, side: Int, data: Dynamic, now: Int) -> Step(State) {
  case decode.run(data, pick_decoder()) {
    Ok(Pick(n, i)) ->
      case stale(s, n) {
        True -> nothing(s)
        False -> accept(s, side, i, now)
      }
    Error(_) -> nothing(s)
  }
}

/// 人もボットも通る口。Playing・切断中でない・自分がロックされていない・範囲内のときだけ受理
fn accept(s: State, side: Int, i: Int, now: Int) -> Step(State) {
  case s.phase, s.paused, get(s.foul, side), i >= 0 && i < list.length(s.q.choices) {
    // 予告帯の間(now < started)は押せない。制限時間は帯が消えてから数える
    Playing, False, False, True if now >= s.started -> {
      let s1 = State(..s, mine: put(s.mine, side, Some(i)))
      case i == s1.q.answer {
        True -> resolve(s1, side, now)
        False -> {
          let s2 = State(..s1, foul: put(s1.foul, side, True))
          case s2.foul.0 && s2.foul.1 {
            True -> void(s2, now)
            False -> nothing(s2)
          }
        }
      }
    }
    _, _, _, _ -> nothing(s)
  }
}

fn reveal_cue(s: State, rec: Round) -> minigame.Cue {
  Cue("reveal", [
    #("n", json.int(rec.n)),
    #("game", json.string("wordquiz")),
    #("result", json.string(rec.result)),
    #("answer", json.int(s.q.answer)),
    #("word", json.string(rec.word.word)),
  ])
}

fn show(s: State, rec: Round, decided: Option(minigame.Outcome), now: Int) -> State {
  State(
    ..s,
    phase: Reveal,
    until: now + defs.wq_reveal_hold_ms,
    shown: Some(rec),
    decided: decided,
    log: [rec, ..s.log],
  )
}

/// side が先に正解した: 1点。need に達したら試合の結果を持つ
fn resolve(s: State, side: Int, now: Int) -> Step(State) {
  let wins = case side {
    0 -> #(s.wins.0 + 1, s.wins.1)
    _ -> #(s.wins.0, s.wins.1 + 1)
  }
  let rec = Round(s.n, quiz.form_name(s.q.form), s.q.word, side_name(side), Some(int_max0(now - s.started)), s.foul)
  let decided = case wins.0 >= s.need, wins.1 >= s.need {
    True, _ -> Some(Outcome(0, "played", wins))
    _, True -> Some(Outcome(1, "played", wins))
    _, _ -> None
  }
  let s2 = show(State(..s, wins: wins, voids: 0), rec, decided, now)
  Step(s2, [reveal_cue(s2, rec)], None)
}

/// 点なし(両者お手つき・時間切れ)。連続が wq_void_cap に達したらコインで決める
fn void(s: State, now: Int) -> Step(State) {
  let voids = s.voids + 1
  let rec = Round(s.n, quiz.form_name(s.q.form), s.q.word, "timeout", None, s.foul)
  let #(decided, r2) = case voids >= defs.wq_void_cap {
    True -> {
      let #(k, r) = rng.below(s.rng, 2)
      #(Some(Outcome(k, "coin", s.wins)), r)
    }
    False -> #(None, s.rng)
  }
  let s2 = show(State(..s, voids: voids, rng: r2), rec, decided, now)
  Step(s2, [reveal_cue(s2, rec)], None)
}

fn side_name(side: Int) -> String {
  case side {
    0 -> "a"
    _ -> "b"
  }
}

/// 時間の経過。締切で点なし、公開のあとは次の問題へ(または結果を返す)
pub fn tick(s: State, now: Int) -> Step(State) {
  case s.paused, s.phase, now >= s.until {
    False, Playing, True -> void(s, now)
    False, Reveal, True ->
      case s.decided {
        Some(o) -> Step(s, [], Some(o))
        None -> nothing(next_question(s, now))
      }
    _, _, _ -> nothing(s)
  }
}

fn next_question(s: State, now: Int) -> State {
  let assert Ok(#(pair, rest, used)) = quiz.next(s.rest, s.window, s.used)
  let #(q, r2) = quiz.make(s.deck, pair, s.rng)
  State(
    ..s,
    phase: Playing,
    n: s.n + 1,
    rest: rest,
    used: used,
    q: q,
    move_ms: quiz.move_ms(q.form),
    foul: #(False, False),
    mine: #(None, None),
    until: now + defs.wq_intro_ms + quiz.move_ms(q.form),
    started: now + defs.wq_intro_ms,
    shown: None,
    rng: r2,
  )
}

/// 切断で止める・再開する。残り時間を保存し、戻ったら続きから数える(ボットの基準の started も同じだけずらす)
pub fn pause(s: State, on: Bool, now: Int) -> State {
  case on, s.paused {
    True, False -> State(..s, paused: True, remaining: int_max0(s.until - now), paused_at: now)
    False, True ->
      State(..s, paused: False, until: now + s.remaining, started: s.started + int_max0(now - s.paused_at))
    _, _ -> s
  }
}

// ---- ボット ----

/// ボットが動く計画。押せない状態なら Error(started は予告帯が消える時刻なので、ボットの間合いも帯のあとから)
pub fn bot_plan(s: State, side: Int) -> Result(BotPlan, Nil) {
  case s.phase, s.paused, get(s.foul, side) {
    Playing, False, False -> {
      let #(lo, hi) = quiz.bot_range(s.q.form)
      Ok(BotPlan(s.started, s.n, lo, hi, 0, 1))
    }
    _, _, _ -> Error(Nil)
  }
}

/// ボットの1手: 確率 wq_bot_acc_pct で正解、外れたら誤答を1つ。人と同じ accept を通る
pub fn bot_move(s: State, side: Int, now: Int) -> Step(State) {
  let #(k, r1) = rng.below(s.rng, 100)
  let wrong = list.length(s.q.choices) - 1
  let #(j, r2) = rng.below(r1, wrong)
  let i = case k < defs.wq_bot_acc_pct || wrong < 1 {
    True -> s.q.answer
    False ->
      case j >= s.q.answer {
        True -> j + 1
        False -> j
      }
  }
  accept(State(..s, rng: r2), side, i, now)
}
