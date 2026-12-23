//// メイクテンの見え方(受け手ごと)と、終局後の履歴。形は PROTOCOL.md。
//// 後出し防止の出口: 答え(answer)は状態から一切出さない。式 expr は公開(Reveal)のあとだけ、
//// 勝者の式か時間切れの答えの例として載る。自分の合体の記録 mine は本人にだけ載せる。
//// 玉 orbs(各側のいまの札)は全員に見える。式・合体の記録は含まない。

import frac
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import make10.{type Round, type State, Playing, Reveal, get}
import make10_logic.{type Merge}

fn merge_json(m: Merge) -> Json {
  json.object([#("a", json.int(m.a)), #("o", json.string(m.op)), #("b", json.int(m.b))])
}

fn pair(t: #(a, a), f: fn(a) -> Json) -> Json {
  json.preprocessed_array([f(t.0), f(t.1)])
}

fn ints(xs: List(Int)) -> Json {
  json.array(xs, json.int)
}

pub fn log_json(s: State) -> List(Json) {
  s.log
  |> list.reverse
  |> list.map(fn(r: Round) {
    json.object([
      #("n", json.int(r.n)),
      #("tier", json.int(r.tier)),
      #("nums", json.preprocessed_array([ints(r.nums.0), ints(r.nums.1)])),
      #("result", json.string(r.result)),
      #("expr", json.string(r.exprs.0)),
    ])
  })
}

/// その側の「いまの玉」(合体後の札)を表示用の文字列で。記録が再生できなければ最初の4つ
fn orbs(s: State, side: Int) -> Json {
  let nums = get(s.nums, side)
  let cards = case make10_logic.replay(nums, get(s.merges, side)) {
    Ok(cs) -> list.map(cs, frac.show)
    Error(_) -> list.map(nums, fn(n) { frac.show(frac.of_int(n)) })
  }
  json.array(cards, json.string)
}

/// side は 0/1 なら選手、None なら観戦
pub fn view(s: State, side: Option(Int)) -> Json {
  let status = case s.phase, s.decided {
    Playing, _ -> "playing"
    Reveal, Some(_) -> "done"
    Reveal, None -> "revealing"
  }
  let side_name = case side {
    Some(0) -> json.string("a")
    Some(_) -> json.string("b")
    None -> json.null()
  }
  let mine = case side {
    Some(sd) -> json.array(get(s.merges, sd), merge_json)
    None -> json.null()
  }
  let viewer = case side {
    Some(sd) -> sd
    None -> 0
  }
  let #(result, expr) = case s.phase, s.shown {
    Reveal, Some(r) -> #(json.string(r.result), json.string(get(r.exprs, viewer)))
    _, _ -> #(json.null(), json.null())
  }
  json.object([
    #("game", json.string("make10")),
    #("n", json.int(s.n)),
    #("status", json.string(status)),
    #("side", side_name),
    #("tier", json.int(s.tier)),
    #("nums", ints(get(s.nums, viewer))),
    #("orbs", json.preprocessed_array([orbs(s, 0), orbs(s, 1)])),
    #("mine", mine),
    #("progress", pair(#(list.length(s.merges.0), list.length(s.merges.1)), json.int)),
    #("passed", pair(s.passed, json.bool)),
    #("hp", pair(make10.hp(s), json.int)),
    #("result", result),
    #("expr", expr),
    #("wins", pair(s.wins, json.int)),
    #("need", json.int(s.need)),
    #("timeouts", json.int(s.timeouts)),
    #("totalMs", json.int(s.move_ms)),
    #("deadlineAt", json.int(s.until)),
    #("remainMs", json.int(s.remaining)),
    #("paused", json.bool(s.paused)),
  ])
}
