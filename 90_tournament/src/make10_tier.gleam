//// メイクテンの難易度。「解の数」で問題を 易(0)・中(1)・難(2) に分け、ラウンドごとに段階を選んで
//// 2人に同じ段階の問題(別の数)を配る。定義は design_make10.md 第13章。
//// 表 make10_tier_table は tools/gen_tiers.mjs の生成物。count は同じ定義の Gleam 版で、
//// test/make10_tier_test.gleam が全 495 組で表と一致することを確かめる。

import defs
import frac.{type Frac}
import gleam/int
import gleam/list
import gleam/result
import gleam/set.{type Set}
import gleam/string
import make10_logic.{type Merge, Merge}
import make10_tier_table
import rng
import util

type E {
  Num(Int)
  Bin(op: String, l: E, r: E)
}

const ops = ["+", "-", "*", "/"]

fn flatten(op: String, e: E) -> List(E) {
  case e {
    Bin(o, l, r) if o == op -> list.append(flatten(op, l), flatten(op, r))
    _ -> [e]
  }
}

/// 交換法則・結合法則を畳んだ正準形。+ と × は同じ演算の入れ子を平らにして項を整列、− と ÷ はそのまま
fn canon(e: E) -> String {
  case e {
    Num(n) -> int.to_string(n)
    Bin(op, l, r) ->
      case op == "+" || op == "*" {
        True -> {
          let terms =
            flatten(op, e) |> list.map(canon) |> list.sort(string.compare)
          op <> "(" <> string.join(terms, ",") <> ")"
        }
        False -> op <> "(" <> canon(l) <> "," <> canon(r) <> ")"
      }
  }
}

fn collect(xs: List(#(Frac, E)), found: Set(String)) -> Set(String) {
  case xs {
    [#(f, e)] ->
      case make10_logic.is_ten([f]) {
        True -> set.insert(found, canon(e))
        False -> found
      }
    _ -> {
      let idx = util.seq(0, list.length(xs))
      list.fold(idx, found, fn(acc, a) {
        list.fold(idx, acc, fn(acc2, b) {
          case a == b {
            True -> acc2
            False ->
              list.fold(ops, acc2, fn(acc3, o) {
                case make10_logic.take2(xs, Merge(a, o, b)) {
                  Error(_) -> acc3
                  Ok(#(x, y, rest)) ->
                    case frac.apply(x.0, o, y.0) {
                      Error(_) -> acc3
                      Ok(r) ->
                        collect(list.append(rest, [#(r, Bin(o, x.1, y.1))]), acc3)
                    }
                }
              })
          }
        })
      })
    }
  }
}

/// 解の数: 10 を作る式の種類の数(交換・結合の重複を除く)。解けなければ 0
pub fn count(nums: List(Int)) -> Int {
  nums
  |> list.map(fn(n) { #(frac.of_int(n), Num(n)) })
  |> collect(set.new())
  |> set.size
}

/// 解の数から段階へ。0=易 1=中 2=難。解けない(0)は -1
pub fn tier_of(c: Int) -> Int {
  case c <= 0 {
    True -> -1
    False ->
      case c <= defs.m10_tier_hard_max {
        True -> 2
        False ->
          case c >= defs.m10_tier_easy_min {
            True -> 0
            False -> 1
          }
      }
  }
}

pub fn keys(tier: Int) -> List(Int) {
  case tier {
    0 -> make10_tier_table.easy
    1 -> make10_tier_table.mid
    _ -> make10_tier_table.hard
  }
}

/// 小さい順の4桁の整数(1158)を4つの数に
pub fn nums_of_key(k: Int) -> List(Int) {
  [k / 1000, k / 100 % 10, k / 10 % 10, k % 10]
}

/// その段階の組を一様に1つ引き、並びを乱数で替えて、答えといっしょに返す
fn draw(tier: Int, seed: Int) -> #(List(Int), List(Merge), Int) {
  let ks = keys(tier)
  let #(i, s2) = rng.below(seed, list.length(ks))
  let key = util.at(ks, i) |> result.unwrap(1234)
  let #(nums, s3) = rng.shuffle(nums_of_key(key), s2)
  case make10_logic.solve(nums) {
    Ok(ans) -> #(nums, ans, s3)
    Error(_) -> #(defs.m10_fallback, result.unwrap(make10_logic.solve(defs.m10_fallback), []), s3)
  }
}

/// 1ラウンドぶんの配り: 段階と、2人それぞれの問題・答え
pub type Deal {
  Deal(
    tier: Int,
    nums: #(List(Int), List(Int)),
    answer: #(List(Merge), List(Merge)),
    seed: Int,
  )
}

pub fn new_round(seed: Int) -> Deal {
  let #(tier, s1) = rng.below(seed, defs.m10_tiers)
  let #(na, aa, s2) = draw(tier, s1)
  let #(nb, ab, s3) = draw(tier, s2)
  Deal(tier, #(na, nb), #(aa, ab), s3)
}
