//// 単語クイズを部屋に載せたときの確かめ: ボットだけの優勝・同じ seed で同じ優勝者・setopt と settings.options。

import bracket.{Done}
import clock
import defs
import flow
import gleam/json
import gleam/list
import games
import gleam/option.{None, Some}
import gleam/string
import room.{type Room}
import study
import util
import view

fn wq_lobby(n: Int, seed: Int) -> Room {
  let r = room.new("TEST", "ホスト", False, seed, 0)
  let r2 =
    list.fold(util.seq(0, n), r, fn(acc, _) {
      let assert Ok(r2) = flow.add_bot(acc, 0)
      r2
    })
  let assert Ok(r3) = flow.set_game(r2, "wordquiz")
  r3
}

fn run_until_done(r: Room, t: Int, limit: Int) -> Room {
  case r.phase == room.Finished || t > limit {
    True -> r
    False -> run_until_done(clock.tick(r, t), t + defs.tick_ms, limit)
  }
}

pub fn wordquiz_bots_play_to_the_end_test() {
  list.each([2, 3, 5, 8, 16], fn(n) {
    let assert Ok(r) = flow.draw(wq_lobby(n, 300 + n), 0)
    let done = run_until_done(r, 0, 3_000_000)
    assert done.phase == room.Finished
    let assert Some(br) = done.bracket
    assert list.all(br.matches, fn(m) { m.state == Done })
    assert list.count(br.matches, fn(m) { m.reason != "bye" }) == n - 1
    // 終わった試合の履歴(log)が入っている
    assert list.all(br.matches, fn(m) { m.reason == "bye" || m.log != [] })
  })
}

pub fn wordquiz_same_seed_same_champion_test() {
  let go = fn() {
    let assert Ok(r) = flow.draw(wq_lobby(5, 91), 0)
    run_until_done(r, 0, 3_000_000).champion
  }
  assert go() == go()
}

/// 大会では tseed が決まり、試合ごとの slot が違う(最初の問題が試合ごとに変わる)
pub fn wordquiz_first_questions_differ_by_match_test() {
  let assert Ok(r) = flow.draw(wq_lobby(8, 5), 0)
  let r2 = clock.tick(r, defs.draw_hold_ms + 1)
  let assert Some(br) = r2.bracket
  let views =
    bracket.round_matches(br, 0)
    |> list.map(fn(m) {
      let assert Ok(#(_, g)) = flow.current(r2, m.id)
      json.to_string(games.view(g, None))
    })
  assert list.length(views) == 4
  assert list.unique(views) |> list.length > 1
}

pub fn setopt_test() {
  let r = wq_lobby(2, 1)
  let assert Ok(r2) = flow.set_opt(r, "deck", "sample")
  assert flow.set_opt(r, "deck", "nothing") == Error("bad_input")
  assert flow.set_opt(r, "nokey", "sample") == Error("bad_input")
  let assert Ok(p) = room.find(r2, r2.host_pid)
  let j = view.state_json(r2, p, 0)
  assert string.contains(j, "\"options\":[{\"key\":\"deck\",\"value\":\"sample\"")
  assert string.contains(j, "\"id\":\"sample\"")
  // 出題形式: 既定は「混ぜる」。選べて、知らない値は断る。選んだ値は settings.options に出る
  assert string.contains(j, "{\"key\":\"form\",\"value\":\"mix\"")
  assert string.contains(j, "{\"id\":\"def2en\",\"label\":\"定義→英\"}")
  assert flow.set_opt(r, "form", "zzz") == Error("bad_input")
  let assert Ok(r3) = flow.set_opt(r2, "form", "ja2en")
  let assert Ok(p3) = room.find(r3, r3.host_pid)
  assert string.contains(view.state_json(r3, p3, 0), "{\"key\":\"form\",\"value\":\"ja2en\"")
  // じゃんけんには設定が無い
  let rps_room = room.new("TEST", "ホスト", True, 1, 0)
  let assert Ok(p2) = room.find(rps_room, rps_room.host_pid)
  assert string.contains(view.state_json(rps_room, p2, 0), "\"options\":[]")
  // 組み合わせを決めたあとは変えられない
  let assert Ok(drawn) = flow.draw(r2, 0)
  assert flow.set_opt(drawn, "deck", "sample") == Error("not_in_lobby")
}

/// 待ち時間の学習: ロビーでは5枚。試合が進行中なら、いま出題中の語は誰に対しても出ない。単語クイズ以外は空
pub fn study_for_player_test() {
  let r = wq_lobby(8, 5)
  let host = r.host_pid
  let j = study.for_player(r, host, 1)
  assert string.starts_with(j, "{\"t\":\"study\",\"cards\":[{")
  assert list.length(string.split(j, "\"word\":")) == defs.study_cards + 1
  let assert Ok(d) = flow.draw(r, 0)
  let live = clock.tick(d, defs.draw_hold_ms + 1)
  let assert Some(br) = live.bracket
  let words =
    list.flat_map(br.matches, fn(m) {
      case flow.current(live, m.id) {
        Ok(#(_, g)) -> games.current_words(g)
        Error(_) -> []
      }
    })
  assert words != []
  list.each(util.seq(1, 40), fn(seed) {
    let j = study.for_player(live, host, seed)
    list.each(words, fn(w) { assert !string.contains(j, "\"word\":\"" <> w <> "\"") })
  })
  // 単語クイズ以外は空
  let rps_room = room.new("TEST", "ホスト", False, 1, 0)
  assert study.for_player(rps_room, rps_room.host_pid, 1) == "{\"t\":\"study\",\"cards\":[]}"
}
