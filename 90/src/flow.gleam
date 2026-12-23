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
import gleam/result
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
  // 抽選の前に、切れている人と画面が裏の人は外して観戦者にする(来ない人を試合の席で待たない)。
  // 外れた人は「もう一度」でまた席に着ける
  let out = fn(p) { room.is_away(p, now) || room.is_hidden(r, p) }
  let away = list.filter(room.players(r), out)
  let ps = list.filter(room.players(r), fn(p) { !out(p) })
  case r.phase, list.length(ps) {
    Lobby, n if n >= 2 -> {
      let r0 = list.fold(away, r, fn(acc, p) { room.set_role(acc, p.pid, Out) })
      let #(seed, r1) = next_seed(r0)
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
          ready_at: ready_all(br, now + defs.draw_hold_ms),
          waiting: [],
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

/// Ready の試合すべてに同じ開始時刻を付ける(抽選のあと)
fn ready_all(br: bracket.Bracket, at: Int) -> dict.Dict(String, Int) {
  br.matches
  |> list.filter(fn(m) { m.state == Ready })
  |> list.map(fn(m) { #(m.id, at) })
  |> dict.from_list
}

/// 開始待ちの試合の、いちばん早い開始時刻を next_start_at に写す(無ければ 0)
fn sync_next_start(r: Room) -> Room {
  let ts = case r.bracket {
    None -> []
    Some(br) ->
      br.matches
      |> list.filter(fn(m) { m.state == Ready })
      |> list.filter_map(fn(m) { dict.get(r.ready_at, m.id) })
  }
  Room(..r, next_start_at: list.reduce(ts, int.min) |> result.unwrap(0))
}

/// 両者がそろい、開始時刻(ready_at)を過ぎた試合の id(試合の並び順)
pub fn due_matches(r: Room, now: Int) -> List(String) {
  case r.bracket {
    None -> []
    Some(br) ->
      br.matches
      |> list.filter(fn(m) { m.state == Ready && dict.get(r.ready_at, m.id) |> result.unwrap(0) <= now })
      |> list.map(fn(m) { m.id })
  }
}

/// 1試合を始める(順次開始)。そのラウンドで最初の試合なら roundStart も出す。
/// 始めた時点で切れている選手は、待たずに不戦敗にする
pub fn start_match(r: Room, mid: String, now: Int) -> Room {
  case get_bracket(r) {
    Error(_) -> r
    Ok(br) ->
      case bracket.find(br, mid) {
        Ok(m) if m.state == Ready -> {
          let r1 = case m.round > r.round_started {
            False -> r
            True ->
              room.emit(
                Room(..r, round_started: m.round),
                "roundStart",
                [#("round", json.int(m.round)), #("name", json.string(bracket.round_name(m.round, br.rounds)))],
                now,
              )
          }
          let #(seed, r2) = next_seed(r1)
          let g = games.init(r2.game_id, Ctx(seed, now, r2.tseed, slot_of(br, m.id), r2.opts))
          let r3 =
            Room(
              ..r2,
              bracket: Some(bracket.set_state(br, m.id, Playing)),
              games: dict.insert(r2.games, m.id, g),
              ready_at: dict.delete(r2.ready_at, m.id),
            )
          let r4 =
            room.emit(
              r3,
              "matchStart",
              [#("match", json.string(m.id)), #("a", pid_json(m.a.pid)), #("b", pid_json(m.b.pid))],
              now,
            )
          let r5 = sync_next_start(r4)
          case away_loser(r5, m, now) {
            Some(loser) -> forfeit(r5, mid, m, loser, now)
            None -> r5
          }
        }
        _ -> r
      }
  }
}

/// 切れている選手の側のうち、負ける側。両方切れていれば、先に切れた(最後に見えた時刻が古い)方。切れていなければ None
pub fn away_loser(r: Room, m: Match, now: Int) -> Option(Int) {
  let away =
    list.filter([0, 1], fn(side) {
      case bracket.side_pid(m, side) {
        Some(pid) ->
          case room.find(r, pid) {
            Ok(p) -> room.is_away(p, now)
            Error(_) -> True
          }
        None -> False
      }
    })
  let seen = fn(side) {
    case bracket.side_pid(m, side) {
      Some(pid) ->
        case room.find(r, pid) {
          Ok(p) -> p.last_seen
          Error(_) -> 0
        }
      None -> 0
    }
  }
  case away {
    [s0, s1] ->
      case seen(s0) <= seen(s1) {
        True -> Some(s0)
        False -> Some(s1)
      }
    [s0] -> Some(s0)
    _ -> None
  }
}

/// 切断の不戦敗: forfeit の cue を出して、相手の勝ちにする
pub fn forfeit(r: Room, mid: String, m: Match, loser: Int, now: Int) -> Room {
  let r1 = room.emit(r, "forfeit", [#("match", json.string(mid)), #("pid", pid_json(bracket.side_pid(m, loser)))], now)
  finish_match(r1, mid, 1 - loser, "forfeit", now)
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
              waiting: list.filter(r.waiting, fn(x) { x != mid }),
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
              // 次の試合の両者がそろったら、その試合だけが「勝ち上がりを見せたあと」に始まる(止まった試合を待たない)
              let r5 = case bracket.find(br2, nid) {
                Ok(nm) if nm.state == Ready ->
                  Room(..r4, ready_at: dict.insert(r4.ready_at, nid, now + defs.round_hold_ms))
                _ -> r4
              }
              sync_next_start(r5)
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
            // 切断を待つ: 不戦敗の猶予を打ち切らず、戻るまで試合を止めておく
            "wait" -> Room(..r, waiting: [mid, ..list.filter(r.waiting, fn(x) { x != mid })])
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
        ready_at: dict.new(),
        waiting: [],
        saved: False,
        // 敗退・抽選で外れた人は席に戻る。自分で観戦を選んだ人・あとから入った観戦者は観戦のまま(ロビーで切り替えられる)
        people: list.map(r.people, fn(p) {
          case p.role {
            room.Out -> room.Person(..p, role: Player)
            _ -> p
          }
        }),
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
