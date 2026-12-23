//// じゃんけんの見え方(受け手ごと)と、終局後の履歴。形は PROTOCOL.md。
//// 後出し防止の出口: 手(hands)は公開のあとだけ、選んだ手(mine)は本人にだけ載せる。

import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import rps.{type State, Choosing, Reveal, get, hand_name}

pub fn log_json(s: State) -> List(Json) {
  s.log
  |> list.reverse
  |> list.map(fn(r) {
    json.object([
      #("n", json.int(r.n)),
      #("hands", json.array([hand_name(r.a), hand_name(r.b)], json.string)),
      #("result", json.string(r.result)),
      #("auto", json.array([r.byauto.0, r.byauto.1], json.bool)),
    ])
  })
}

/// 受け手ごとの見え方(PROTOCOL.md の「じゃんけんの match.game」)。side は 0/1 なら選手、None なら観戦。
/// 手(hands)は公開のあとだけ載る。選んだ手(mine)は本人にしか載らない。
pub fn view(s: State, side: Option(Int)) -> Json {
  let status = case s.phase, s.decided {
    Choosing, _ -> "choosing"
    Reveal, Some(_) -> "done"
    Reveal, None -> "revealing"
  }
  let #(locked, opp_locked, mine) = case side {
    Some(sd) -> #(get(s.locked, sd), get(s.locked, 1 - sd), get(s.sel, sd))
    None -> #(s.locked.0, s.locked.1, None)
  }
  let side_name = case side {
    Some(0) -> json.string("a")
    Some(_) -> json.string("b")
    None -> json.null()
  }
  let #(hands, result, by_auto) = case s.phase, s.shown {
    Reveal, Some(r) -> #(
      json.array([hand_name(r.a), hand_name(r.b)], json.string),
      json.string(r.result),
      json.array([r.byauto.0, r.byauto.1], json.bool),
    )
    _, _ -> #(json.null(), json.null(), json.array([False, False], json.bool))
  }
  json.object([
    #("game", json.string("rps")),
    #("n", json.int(s.n)),
    #("status", json.string(status)),
    #("side", side_name),
    #("mine", json.nullable(mine, fn(h) { json.string(hand_name(h)) })),
    #("locked", json.bool(locked)),
    #("oppLocked", json.bool(opp_locked)),
    #("hands", hands),
    #("result", result),
    #("auto", by_auto),
    #("wins", json.array([s.wins.0, s.wins.1], json.int)),
    #("need", json.int(s.need)),
    #("drawCount", json.int(s.draws)),
    #("deadlineAt", json.int(s.until)),
    #("remainMs", json.int(s.remaining)),
    #("paused", json.bool(s.paused)),
  ])
}
