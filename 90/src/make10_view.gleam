//// メイクテンの見え方(受け手ごと)と、終局後の履歴。形は PROTOCOL.md。
//// 後出し防止の出口: 答え(answer)は状態から一切出さない。式 expr は公開(Reveal)のあとだけ、
//// 勝者の式か時間切れの答えの例として載る。自分の合体の記録 mine は本人にだけ載せる。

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

pub fn log_json(s: State) -> List(Json) {
  s.log
  |> list.reverse
  |> list.map(fn(r: Round) {
    json.object([
      #("n", json.int(r.n)),
      #("nums", json.array(r.nums, json.int)),
      #("result", json.string(r.result)),
      #("expr", json.string(r.expr)),
    ])
  })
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
  let #(result, expr) = case s.phase, s.shown {
    Reveal, Some(r) -> #(json.string(r.result), json.string(r.expr))
    _, _ -> #(json.null(), json.null())
  }
  json.object([
    #("game", json.string("make10")),
    #("n", json.int(s.n)),
    #("status", json.string(status)),
    #("side", side_name),
    #("nums", json.array(s.nums, json.int)),
    #("mine", mine),
    #("progress", pair(#(list.length(s.merges.0), list.length(s.merges.1)), json.int)),
    #("passed", pair(s.passed, json.bool)),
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
