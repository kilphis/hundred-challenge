//// 試合の進行(純関数): 組み合わせ決定・ラウンド開始・入力・時間経過・切断・勝ち上がり。
//// 部屋の状態を受け取り、新しい状態を返す。画面へ送る cue は Room.pending に積まれる。

import bracket.{type Match, Playing, Ready}
import defs
import games
import gleam/dict
import gleam/dynamic.{type Dynamic}
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import minigame.{type Cue, type Step, Ctx, Outcome}
import rng
import room.{type Room, Finished, Lobby, Out, Player, Room, Running}

pub fn pid_json(p: Option(String)) -> json.Json {
  json.nullable(p, json.string)
}

pub fn side_of(m: Match, pid: String) -> Option(Int) {
  case m.a.pid == Some(pid), m.b.pid == Some(pid) {
    True, _ -> Some(0)
    _, True -> Some(1)
    _, _ -> None
  }
}

fn next_seed(r: Room) -> #(Int, Room) {
  let #(k, r2) = rng.below(r.rng, 1_000_000_000)
  #(k, Room(..r, rng: r2))
}

fn get_bracket(r: Room) -> Result(bracket.Bracket, Nil) {
  option.to_result(r.bracket, Nil)
}

// ---- 組み合わせ ----

/// ホストが「組み合わせを決める」。ロビーで2人以上のとき。失敗は err の code を返す
pub fn draw(r: Room, now: Int) -> Result(Room, String) {
  let ps = room.players(r)
  case r.phase, list.length(ps) {
    Lobby, n if n >= 2 -> {
      let #(seed, r1) = next_seed(r)
      let br = bracket.make(list.map(ps, fn(p) { p.pid }), seed)
      let order =
        bracket.round_matches(br, 0)
        |> list.flat_map(fn(m) { [m.a.pid, m.b.pid] })
      let r2 =
        Room(
          ..r1,
          phase: Running,
          bracket: Some(br),
          games: dict.new(),
          tseed: { seed * 48_271 + 11 } % 2_147_483_647,
          away_since: dict.new(),
          round_started: -1,
          next_start_at: now + defs.draw_hold_ms,
          champion: None,
          saved: False,
        )
      let r3 = room.emit(r2, "draw", [#("order", json.array(order, pid_json))], now)
      Ok(
        list.fold(bracket.round_matches(br, 0), r3, fn(acc, m) {
          case m.reason == "bye" {
            True ->
              room.emit(acc, "bye", [#("match", json.string(m.id)), #("pid", pid_json(bracket.winner_pid(m)))], now)
            False -> acc
          }
        }),
      )
    }
    Lobby, _ -> Error("too_few")
    _, _ -> Error("not_in_lobby")
  }
}

pub fn start_round(r: Room, round: Int, now: Int) -> Room {
  case get_bracket(r) {
    Error(_) -> r
    Ok(br) -> {
      let r1 =
        room.emit(
          Room(..r, round_started: round),
          "roundStart",
          [#("round", json.int(round)), #("name", json.string(bracket.round_name(round, br.rounds)))],
          now,
        )
      list.fold(bracket.round_matches(br, round), r1, fn(acc, m) {
        case m.state == Ready {
          False -> acc
          True -> {
            let #(seed, acc1) = next_seed(acc)
            let g = games.init(acc1.game_id, Ctx(seed, now, acc1.tseed, slot_of(br, m.id), acc1.opts))
            let br2 = case acc1.bracket {
              Some(b) -> bracket.set_state(b, m.id, Playing)
              None -> br
            }
            let acc2 = Room(..acc1, bracket: Some(br2), games: dict.insert(acc1.games, m.id, g))
            room.emit(
              acc2,
              "matchStart",
              [#("match", json.string(m.id)), #("a", pid_json(m.a.pid)), #("b", pid_json(m.b.pid))],
              now,
            )
          }
        }
      })
    }
  }
}

// ---- 決着 ----

/// 試合を決着させる。勝者を次の枠へ、敗者は観戦者へ。最終戦なら優勝
pub fn finish_match(r: Room, mid: String, winner: Int, reason: String, now: Int) -> Room {
  case get_bracket(r) {
    Error(_) -> r
    Ok(br) ->
      case bracket.find(br, mid) {
        Error(_) -> r
        Ok(m) -> {
          let log = case dict.get(r.games, mid) {
            Ok(g) -> games.log(g)
            Error(_) -> []
          }
          let br2 =
            bracket.finish(br, mid, winner, reason)
            |> bracket.update(mid, fn(x) { bracket.Match(..x, log: log) })
          let wpid = bracket.side_pid(m, winner)
          let lpid = bracket.side_pid(m, 1 - winner)
          let r1 =
            Room(
              ..r,
              bracket: Some(br2),
              games: dict.delete(r.games, mid),
              away_since: dict.delete(r.away_since, mid),
            )
          let r2 =
            room.emit(
              r1,
              "matchEnd",
              [
                #("match", json.string(mid)),
                #("winner", pid_json(wpid)),
                #("loser", pid_json(lpid)),
                #("reason", json.string(reason)),
              ],
              now,
            )
          let r3 = case lpid {
            Some(p) -> room.set_role(r2, p, Out)
            None -> r2
          }
          case m.next, wpid {
            Some(#(nid, nside)), Some(w) -> {
              let r4 =
                room.emit(
                  r3,
                  "advance",
                  [
                    #("match", json.string(mid)),
                    #("pid", json.string(w)),
                    #("to", json.string(nid)),
                    #("side", json.int(nside)),
                  ],
                  now,
                )
              case bracket.round_done(br2, m.round) {
                True -> Room(..r4, next_start_at: now + defs.round_hold_ms)
                False -> r4
              }
            }
            _, Some(w) ->
              room.emit(Room(..r3, phase: Finished, champion: Some(w)), "champion", [#("pid", json.string(w))], now)
            _, None -> r3
          }
        }
      }
  }
}

fn emit_game_cues(r: Room, mid: String, cues: List(Cue), now: Int) -> Room {
  list.fold(cues, r, fn(acc, c) {
    room.emit(acc, c.kind, [#("match", json.string(mid)), ..c.data], now)
  })
}

/// 部品が返した Step を反映する。結果が返ったら試合を決着させる(不戦敗なら forfeit の cue を先に出す)
pub fn apply_step(r: Room, mid: String, m: Match, step: Step(games.Game), now: Int) -> Room {
  let r1 = Room(..r, games: dict.insert(r.games, mid, step.state))
  let r2 = emit_game_cues(r1, mid, step.cues, now)
  case step.result {
    Some(Outcome(w, reason, _)) -> {
      let r3 = case reason {
        "forfeit" ->
          room.emit(r2, "forfeit", [#("match", json.string(mid)), #("pid", pid_json(bracket.side_pid(m, 1 - w)))], now)
        _ -> r2
      }
      finish_match(r3, mid, w, reason, now)
    }
    None -> r2
  }
}

pub fn current(r: Room, mid: String) -> Result(#(Match, games.Game), Nil) {
  case r.bracket {
    None -> Error(Nil)
    Some(br) ->
      case bracket.find(br, mid), dict.get(r.games, mid) {
        Ok(m), Ok(g) if m.state == Playing -> Ok(#(m, g))
        _, _ -> Error(Nil)
      }
  }
}

// ---- 入力 ----

/// 選手からの手の入力。選手でない人・終わった試合・不正な入力は黙って無視する
pub fn input(r: Room, pid: String, mid: String, data: Dynamic, now: Int) -> Room {
  case current(r, mid) {
    Error(_) -> r
    Ok(#(m, g)) ->
      case side_of(m, pid) {
        None -> r
        Some(side) -> apply_step(r, mid, m, games.input(g, side, data, now), now)
      }
  }
}

/// ホストの裁定。"a" / "b" が勝ち、"coin" は乱数
pub fn rule(r: Room, mid: String, action: String, now: Int) -> Room {
  case get_bracket(r) {
    Error(_) -> r
    Ok(br) ->
      case bracket.find(br, mid) {
        Ok(m) if m.state == Playing || m.state == Ready ->
          case action {
            "a" -> finish_match(r, mid, 0, "host", now)
            "b" -> finish_match(r, mid, 1, "host", now)
            "coin" -> {
              let #(k, r2) = rng.below(r.rng, 2)
              finish_match(Room(..r, rng: r2), mid, k, "coin", now)
            }
            _ -> r
          }
        _ -> r
      }
  }
}

/// 不戦でない試合の通し番号(その試合より前にある、不戦でない試合の数)。単語クイズが大会内で問題をずらすのに使う
fn slot_of(br: bracket.Bracket, mid: String) -> Int {
  br.matches
  |> list.take_while(fn(x) { x.id != mid })
  |> list.count(fn(x) { x.reason != "bye" })
}

/// ロビーでゲームごとの設定を選ぶ(例 単語帳)。組み合わせを決めたあとは変えられない
pub fn set_opt(r: Room, key: String, value: String) -> Result(Room, String) {
  case r.phase == Lobby, games.opt_ok(r.game_id, key, value) {
    False, _ -> Error("not_in_lobby")
    True, False -> Error("bad_input")
    True, True -> Ok(Room(..r, opts: dict.insert(r.opts, key, value)))
  }
}

/// ロビーでゲームを選ぶ。組み合わせを決めたあとは変えられない
pub fn set_game(r: Room, id: String) -> Result(Room, String) {
  case r.phase == Lobby, games.is_known(id) {
    False, _ -> Error("not_in_lobby")
    True, False -> Error("bad_input")
    True, True -> Ok(Room(..r, game_id: id))
  }
}

/// 優勝のあと、同じ顔ぶれでロビーへ戻る
pub fn again(r: Room, _now: Int) -> Room {
  case r.phase {
    Finished ->
      Room(
        ..r,
        phase: Lobby,
        bracket: None,
        games: dict.new(),
        away_since: dict.new(),
        champion: None,
        round_started: -1,
        next_start_at: 0,
        saved: False,
        people: list.map(r.people, fn(p) { room.Person(..p, role: Player) }),
      )
    _ -> r
  }
}

// ---- ロビーの操作 ----

pub fn add_bot(r: Room, now: Int) -> Result(Room, String) {
  case r.phase == Lobby, list.length(room.players(r)) < defs.max_players {
    True, True -> {
      let nbots = list.count(r.people, fn(p) { p.bot })
      let name = case list.drop(defs.bot_names, nbots) |> list.first {
        Ok(n) -> n
        Error(_) -> "ボット" <> int.to_string(nbots + 1)
      }
      Ok(room.add_person(r, name <> "(bot)", Player, True, now).0)
    }
    False, _ -> Error("not_in_lobby")
    _, False -> Error("room_full")
  }
}

pub fn remove_person(r: Room, pid: String) -> Room {
  case r.phase == Lobby, pid == r.host_pid {
    True, False -> room.remove_person(r, pid)
    _, _ -> r
  }
}
