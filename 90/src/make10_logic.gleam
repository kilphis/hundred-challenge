//// メイクテンの規則(純関数)。画面側 web/games/make10_logic.js と同じ規則

import defs
import frac.{type Frac}
import gleam/int
import gleam/list
import gleam/result
import gleam/string
import rng
import util

/// 合体1つ。いまの札の並びの a 番目と b 番目を `a op b`(a が左)で合体する
/// op は "+" "-" "*" "/"
pub type Merge {
  Merge(a: Int, op: String, b: Int)
}

const ops = ["+", "-", "*", "/"]

/// 札から a・b 番目を取り、残りを返す
pub fn take2(xs: List(x), m: Merge) -> Result(#(x, x, List(x)), Nil) {
  case m.a == m.b {
    True -> Error(Nil)
    False -> {
      use x <- result.try(at(xs, m.a))
      use y <- result.try(at(xs, m.b))
      let rest =
        xs
        |> list.index_map(fn(v, i) { #(i, v) })
        |> list.filter(fn(p) { p.0 != m.a && p.0 != m.b })
        |> list.map(fn(p) { p.1 })
      Ok(#(x, y, rest))
    }
  }
}

fn at(xs: List(x), i: Int) -> Result(x, Nil) {
  case i < 0 {
    True -> Error(Nil)
    False -> util.at(xs, i)
  }
}

fn step(xs: List(Frac), m: Merge) -> Result(List(Frac), Nil) {
  use #(x, y, rest) <- result.try(take2(xs, m))
  use r <- result.map(frac.apply(x, m.op, y))
  list.append(rest, [r])
}

/// 合体の記録を順に再生する。3個まで。a==b・範囲外・ゼロ割・知らない op は Error
pub fn replay(nums: List(Int), ms: List(Merge)) -> Result(List(Frac), Nil) {
  case list.length(ms) > defs.m10_count - 1 {
    True -> Error(Nil)
    False -> list.try_fold(ms, list.map(nums, frac.of_int), step)
  }
}

/// 残り1枚が 10 か
pub fn is_ten(xs: List(Frac)) -> Bool {
  xs == [frac.of_int(defs.m10_target)]
}

/// 10 になる合体の記録を1つ返す(早期終了の深さ優先)
pub fn solve(nums: List(Int)) -> Result(List(Merge), Nil) {
  go(list.map(nums, frac.of_int), [])
}

fn go(xs: List(Frac), acc: List(Merge)) -> Result(List(Merge), Nil) {
  case xs {
    [x] ->
      case is_ten([x]) {
        True -> Ok(list.reverse(acc))
        False -> Error(Nil)
      }
    [] -> Error(Nil)
    _ -> {
      let idx = util.seq(0, list.length(xs))
      let candidates =
        list.flat_map(idx, fn(a) {
          list.flat_map(idx, fn(b) {
            case a == b {
              True -> []
              False -> list.map(ops, fn(o) { Merge(a, o, b) })
            }
          })
        })
      list.find_map(candidates, fn(m) {
        use next <- result.try(step(xs, m))
        go(next, [m, ..acc])
      })
    }
  }
}

/// 解ける4つの数と答えの記録、次の seed。引き直しは m10_retry 回まで、尽きたら m10_fallback
pub fn new_problem(seed: Int) -> #(List(Int), List(Merge), Int) {
  draw_solvable(seed, defs.m10_retry)
}

fn draw_solvable(seed: Int, left: Int) -> #(List(Int), List(Merge), Int) {
  case left <= 0 {
    True -> #(
      defs.m10_fallback,
      result.unwrap(solve(defs.m10_fallback), []),
      seed,
    )
    False -> {
      let #(nums, s2) = draw(seed, defs.m10_count, [])
      case solve(nums) {
        Ok(ans) -> #(nums, ans, s2)
        Error(_) -> draw_solvable(s2, left - 1)
      }
    }
  }
}

fn draw(seed: Int, n: Int, acc: List(Int)) -> #(List(Int), Int) {
  case n <= 0 {
    True -> #(list.reverse(acc), seed)
    False -> {
      let #(v, s2) = rng.below(seed, defs.m10_high - defs.m10_low + 1)
      draw(s2, n - 1, [v + defs.m10_low, ..acc])
    }
  }
}

fn symbol(op: String) -> String {
  case op {
    "+" -> "+"
    "-" -> "−"
    "*" -> "×"
    _ -> "÷"
  }
}

/// 式の文字列。各結果にかっこを付け、最外のかっこだけ外す(例 "(3 + 7) × (1 × 1)")。
/// 残り1枚まで再生できなければ ""
pub fn expr(nums: List(Int), ms: List(Merge)) -> String {
  let start = list.map(nums, fn(n) { #(frac.of_int(n), int.to_string(n)) })
  let folded =
    list.try_fold(ms, start, fn(xs, m) {
      use #(x, y, rest) <- result.try(take2(xs, m))
      use r <- result.map(frac.apply(x.0, m.op, y.0))
      let text = "(" <> x.1 <> " " <> symbol(m.op) <> " " <> y.1 <> ")"
      list.append(rest, [#(r, text)])
    })
  case folded {
    Ok([#(_, text)]) ->
      case string.starts_with(text, "(") {
        True -> text |> string.drop_start(1) |> string.drop_end(1)
        False -> text
      }
    _ -> ""
  }
}
