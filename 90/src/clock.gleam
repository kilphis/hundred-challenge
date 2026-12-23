//// 時間の経過(純関数): ボットの手・切断の一時停止と不戦敗・部品の時計・次のラウンドの開始。
//// 試合の決着や入力そのものは flow.gleam。

import bracket.{type Match, Playing}
import defs
import dict_util
import flow
import games
import gleam/dict
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import rng
import room.{type Room, Room, Running}

fn bot_delay(pid: String, n: Int, side: Int, min_ms: Int, max_ms: Int) -> Int {
  let k = n * 7919 + side * 104_729 + string.length(pid) * 31 + dict_util.hash(pid)
  min_ms + rng.below(k, max_ms - min_ms).0
}

/// ボットの手。いまの出し直しが始まってから、ボットごとにずらした時間が過ぎたら出す
fn bots(r: Room, mid: String, now: Int) -> Room {
  list.fold([0, 1], r, fn(acc, side) {
    case flow.current(acc, mid) {
      Error(_) -> acc
      Ok(#(m, g)) ->
        case bracket.side_pid(m, side) {
          Some(pid) ->
            case room.find(acc, pid), games.bot_wait(g, side) {
              Ok(p), Ok(plan) -> {
                let wait = bot_delay(pid, plan.n, side, plan.min_ms, plan.max_ms) * { plan.stage + 1 } / plan.stages
                let due = p.bot && now >= plan.started + wait
                case due {
                  True -> flow.apply_step(acc, mid, m, games.bot_move(g, side, now), now)
                  False -> acc
                }
              }
              _, _ -> acc
            }
          None -> acc
        }
    }
  })
}

fn away_sides(r: Room, m: Match, now: Int) -> List(Int) {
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
}

fn last_seen(r: Room, m: Match, side: Int) -> Int {
  case bracket.side_pid(m, side) {
    Some(pid) ->
      case room.find(r, pid) {
        Ok(p) -> p.last_seen
        Error(_) -> 0
      }
    None -> 0
  }
}

/// 1試合ぶんの時間経過: 切断なら止めて待つ、待ちきれたら不戦敗、そうでなければボットと部品の時計を進める
fn tick_match(r: Room, mid: String, now: Int) -> Room {
  case flow.current(r, mid) {
    Error(_) -> r
    Ok(#(m, g)) -> {
      let away = away_sides(r, m, now)
      let since = dict.get(r.away_since, mid)
      case away, since {
        [], Ok(_) -> {
          let r1 = Room(..r, away_since: dict.delete(r.away_since, mid), games: dict.insert(r.games, mid, games.pause(g, False, now)))
          let r2 = room.emit(r1, "back", [#("match", json.string(mid))], now)
          tick_match(r2, mid, now)
        }
        [], Error(_) -> {
          let r1 = bots(r, mid, now)
          case flow.current(r1, mid) {
            Ok(#(m2, g2)) -> flow.apply_step(r1, mid, m2, games.tick(g2, now), now)
            Error(_) -> r1
          }
        }
        _, Error(_) -> {
          let who = case away {
            [s, ..] -> bracket.side_pid(m, s)
            [] -> None
          }
          let r1 = Room(..r, away_since: dict.insert(r.away_since, mid, now), games: dict.insert(r.games, mid, games.pause(g, True, now)))
          room.emit(r1, "away", [#("match", json.string(mid)), #("pid", flow.pid_json(who))], now)
        }
        _, Ok(t) ->
          case now - t >= defs.away_wait_ms {
            False -> r
            True -> {
              // 待ちきれた: 切れている側の負け。両方なら、先に切れた(最後に見えた時刻が古い)方の負け
              let loser = case away {
                [s0, s1] ->
                  case last_seen(r, m, s0) <= last_seen(r, m, s1) {
                    True -> s0
                    False -> s1
                  }
                [s0] -> s0
                _ -> 0
              }
              let r1 = room.emit(r, "forfeit", [#("match", json.string(mid)), #("pid", flow.pid_json(bracket.side_pid(m, loser)))], now)
              flow.finish_match(r1, mid, 1 - loser, "forfeit", now)
            }
          }
      }
    }
  }
}

/// 部屋を見回す。試合の時間経過と、次のラウンドの開始
pub fn tick(r: Room, now: Int) -> Room {
  case r.phase, r.bracket {
    Running, Some(br) -> {
      let playing = list.filter(br.matches, fn(m) { m.state == Playing }) |> list.map(fn(m) { m.id })
      let r1 = list.fold(playing, r, fn(acc, mid) { tick_match(acc, mid, now) })
      maybe_start_round(r1, now)
    }
    _, _ -> r
  }
}

fn maybe_start_round(r: Room, now: Int) -> Room {
  case r.phase, r.bracket {
    Running, Some(br) -> {
      let next = r.round_started + 1
      let prev_done = next == 0 || bracket.round_done(br, next - 1)
      case next < br.rounds && prev_done && now >= r.next_start_at {
        True -> flow.start_round(r, next, now)
        False -> r
      }
    }
    _, _ -> r
  }
}

