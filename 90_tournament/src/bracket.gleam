//// トーナメント表(純関数)。組み合わせ・不戦勝・勝ち上がり。通信も時計も知らない。

import gleam/int
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import rng
import util

/// 試合の片側。pid が None なら「まだ決まっていない」。from は seed / bye / winner:<試合ID>
pub type Side {
  Side(pid: Option(String), from: String)
}

pub type MState {
  Waiting
  Ready
  Playing
  Done
}

pub type Match {
  Match(
    id: String,
    round: Int,
    index: Int,
    a: Side,
    b: Side,
    next: Option(#(String, Int)),
    state: MState,
    winner: Option(Int),
    reason: String,
    log: List(Json),
  )
}

pub type Bracket {
  Bracket(size: Int, rounds: Int, order: List(Int), matches: List(Match))
}

/// n 人以上で最小の 2 の冪
pub fn size_for(n: Int) -> Int {
  grow(2, n)
}

fn grow(b: Int, n: Int) -> Int {
  case b >= n {
    True -> b
    False -> grow(b * 2, n)
  }
}

fn log2(b: Int) -> Int {
  case b <= 1 {
    True -> 0
    False -> 1 + log2(b / 2)
  }
}

/// 標準シード順。order(1)=[0]、order(2k) は order(k) の各 s を [s, 2k-1-s] にしたもの
pub fn order(b: Int) -> List(Int) {
  case b <= 1 {
    True -> [0]
    False ->
      order(b / 2)
      |> list.flat_map(fn(s) { [s, b - 1 - s] })
  }
}

pub fn match_id(round: Int, index: Int) -> String {
  "r" <> int.to_string(round) <> "m" <> int.to_string(index)
}

/// 組み合わせを作る。pids は2人以上。seed が同じなら同じ表になる。不戦勝は作ったその場で処理済み
pub fn make(pids: List(String), seed: Int) -> Bracket {
  let n = list.length(pids)
  let b = size_for(n)
  let rounds = log2(b)
  let ord = order(b)
  let #(shuffled, _) = rng.shuffle(pids, seed)
  let seed_side = fn(s: Int) -> Side {
    case util.at(shuffled, s) {
      Ok(pid) -> Side(Some(pid), "seed")
      Error(_) -> Side(None, "bye")
    }
  }
  let ords = list.sized_chunk(ord, 2)
  let first =
    list.index_map(ords, fn(pair, i) {
      let #(sa, sb) = case pair {
        [x, y] -> #(x, y)
        _ -> #(0, 0)
      }
      new_match(0, i, rounds, seed_side(sa), seed_side(sb))
    })
  let later =
    util.seq(1, rounds)
    |> list.flat_map(fn(r) {
      util.seq(0, b / pow2(r + 1))
      |> list.map(fn(i) {
        new_match(
          r,
          i,
          rounds,
          Side(None, "winner:" <> match_id(r - 1, 2 * i)),
          Side(None, "winner:" <> match_id(r - 1, 2 * i + 1)),
        )
      })
    })
  let br = Bracket(b, rounds, ord, list.append(first, later))
  resolve_byes(br)
}

fn pow2(k: Int) -> Int {
  case k <= 0 {
    True -> 1
    False -> 2 * pow2(k - 1)
  }
}

fn new_match(r: Int, i: Int, rounds: Int, a: Side, b: Side) -> Match {
  let next = case r + 1 < rounds {
    True -> Some(#(match_id(r + 1, i / 2), i % 2))
    False -> None
  }
  let st = case a.pid, b.pid {
    Some(_), Some(_) -> Ready
    _, _ -> Waiting
  }
  Match(match_id(r, i), r, i, a, b, next, st, None, "", [])
}

/// 1回戦で片側が不在(bye)の試合を、その場で決着させる
fn resolve_byes(br: Bracket) -> Bracket {
  list.fold(br.matches, br, fn(acc, m) {
    case m.a.from == "bye", m.b.from == "bye" {
      True, False -> finish(acc, m.id, 1, "bye")
      False, True -> finish(acc, m.id, 0, "bye")
      _, _ -> acc
    }
  })
}

pub fn find(br: Bracket, id: String) -> Result(Match, Nil) {
  list.find(br.matches, fn(m) { m.id == id })
}

pub fn update(br: Bracket, id: String, f: fn(Match) -> Match) -> Bracket {
  Bracket(
    ..br,
    matches: list.map(br.matches, fn(m) {
      case m.id == id {
        True -> f(m)
        False -> m
      }
    }),
  )
}

pub fn side_pid(m: Match, side: Int) -> Option(String) {
  case side {
    0 -> m.a.pid
    _ -> m.b.pid
  }
}

pub fn winner_pid(m: Match) -> Option(String) {
  case m.winner {
    Some(s) -> side_pid(m, s)
    None -> None
  }
}

pub fn loser_pid(m: Match) -> Option(String) {
  case m.winner {
    Some(s) -> side_pid(m, 1 - s)
    None -> None
  }
}

/// 試合を決着させ、勝者を次の試合の枠へ入れる(両側がそろえば Ready)
pub fn finish(br: Bracket, id: String, winner: Int, reason: String) -> Bracket {
  case find(br, id) {
    Error(_) -> br
    Ok(m) -> {
      let br2 =
        update(br, id, fn(x) {
          Match(..x, state: Done, winner: Some(winner), reason: reason)
        })
      case m.next, side_pid(m, winner) {
        Some(#(nid, nside)), Some(pid) ->
          update(br2, nid, fn(nm) {
            let filled = fn(s: Side) { Side(..s, pid: Some(pid)) }
            let nm2 = case nside {
              0 -> Match(..nm, a: filled(nm.a))
              _ -> Match(..nm, b: filled(nm.b))
            }
            case nm2.a.pid, nm2.b.pid {
              Some(_), Some(_) -> Match(..nm2, state: Ready)
              _, _ -> nm2
            }
          })
        _, _ -> br2
      }
    }
  }
}

pub fn set_state(br: Bracket, id: String, st: MState) -> Bracket {
  update(br, id, fn(m) { Match(..m, state: st) })
}

pub fn round_matches(br: Bracket, r: Int) -> List(Match) {
  list.filter(br.matches, fn(m) { m.round == r })
}

pub fn round_done(br: Bracket, r: Int) -> Bool {
  round_matches(br, r) |> list.all(fn(m) { m.state == Done })
}

pub fn round_name(r: Int, rounds: Int) -> String {
  case rounds - 1 - r {
    0 -> "決勝"
    1 -> "準決勝"
    2 -> "準々決勝"
    _ -> int.to_string(r + 1) <> "回戦"
  }
}
