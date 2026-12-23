import defs
import frac
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import make10_logic.{Merge}
import simplifile
import util

fn merge_decoder() -> decode.Decoder(make10_logic.Merge) {
  use a <- decode.field("a", decode.int)
  use o <- decode.field("o", decode.string)
  use b <- decode.field("b", decode.int)
  decode.success(Merge(a, o, b))
}

fn case_decoder() {
  use name <- decode.field("name", decode.string)
  use nums <- decode.field("nums", decode.list(decode.int))
  use merges <- decode.field("merges", decode.list(merge_decoder()))
  use res <- decode.field("result", decode.optional(decode.string))
  decode.success(#(name, nums, merges, res))
}

fn cases() -> List(#(String, List(Int), List(make10_logic.Merge), Option(String))) {
  let assert Ok(text) = simplifile.read("spec/make10_cases.json")
  let assert Ok(cs) =
    json.parse(text, {
      use c <- decode.field("cases", decode.list(case_decoder()))
      decode.success(c)
    })
  cs
}

/// 再生した結果を、表の result と同じ書き方(残り1枚の show / 不正は None)にする
fn shown(nums: List(Int), ms: List(make10_logic.Merge)) -> Option(String) {
  case make10_logic.replay(nums, ms) {
    Ok([f]) -> Some(frac.show(f))
    _ -> None
  }
}

pub fn spec_table_test() {
  let cs = cases()
  assert list.length(cs) >= 10
  list.each(cs, fn(c) {
    let #(name, nums, ms, want) = c
    assert #(name, shown(nums, ms)) == #(name, want)
  })
}

pub fn is_ten_test() {
  let ten = make10_logic.replay([3, 7, 1, 1], [
    Merge(0, "+", 1),
    Merge(0, "*", 1),
    Merge(0, "*", 1),
  ])
  assert result.map(ten, make10_logic.is_ten) == Ok(True)
  let eleven = make10_logic.replay([1, 2, 3, 5], [
    Merge(0, "+", 1),
    Merge(0, "+", 1),
    Merge(0, "+", 1),
  ])
  assert result.map(eleven, make10_logic.is_ten) == Ok(False)
}

pub fn partial_replay_test() {
  // 途中の記録(0個・1個)も再生できる。札は末尾に足される
  assert make10_logic.replay([1, 2, 3, 4], []) |> result.map(list.length) == Ok(4)
  assert make10_logic.replay([1, 2, 3, 4], [Merge(0, "+", 1)])
    == Ok([frac.of_int(3), frac.of_int(4), frac.of_int(3)])
}

pub fn expr_test() {
  assert make10_logic.expr([3, 7, 1, 1], [
      Merge(0, "+", 1),
      Merge(0, "*", 1),
      Merge(0, "*", 1),
    ])
    == "(3 + 7) × (1 × 1)"
  // 分数を通る式(8 ÷ (1 − 1 ÷ 5))
  assert make10_logic.expr([1, 1, 5, 8], [
      Merge(1, "/", 2),
      Merge(0, "-", 2),
      Merge(0, "/", 1),
    ])
    == "8 ÷ (1 − (1 ÷ 5))"
  assert make10_logic.expr([1, 2, 3, 4], [Merge(0, "+", 0)]) == ""
}

pub fn solve_known_test() {
  let assert Ok(ms) = make10_logic.solve([1, 1, 5, 8])
  assert shown([1, 1, 5, 8], ms) == Some("10")
  // 1 1 1 1 は 10 にならない
  assert make10_logic.solve([1, 1, 1, 1]) == Error(Nil)
}

/// 1000 問すべて、solve の答えを再生すると 10。引き直しの上限を超えない
pub fn new_problem_1000_test() {
  let final_seed =
    list.fold(util.seq(0, 1000), 20_261_223, fn(seed, _) {
      let #(nums, ans, next) = make10_logic.new_problem(seed)
      assert list.length(nums) == defs.m10_count
      assert list.all(nums, fn(n) { n >= defs.m10_low && n <= defs.m10_high })
      assert list.length(ans) == defs.m10_count - 1
      assert make10_logic.replay(nums, ans) |> result.map(make10_logic.is_ten)
        == Ok(True)
      next
    })
  assert final_seed != 20_261_223
}

pub fn new_problem_deterministic_test() {
  assert make10_logic.new_problem(42) == make10_logic.new_problem(42)
  assert make10_logic.new_problem(1) != make10_logic.new_problem(2)
}

pub fn fallback_is_solvable_test() {
  let assert Ok(ms) = make10_logic.solve(defs.m10_fallback)
  assert make10_logic.replay(defs.m10_fallback, ms)
    |> result.map(make10_logic.is_ten)
    == Ok(True)
}
