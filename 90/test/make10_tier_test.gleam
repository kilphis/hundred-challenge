import defs
import gleam/int
import gleam/list
import gleam/result
import make10_logic
import make10_tier
import make10_tier_table
import util

pub fn count_known_test() {
  // 解けない組
  assert make10_tier.count([1, 1, 1, 1]) == 0
  // 値で数える(札の並び・同じ値の札の入れ替えで増えない)。JS 生成器の値と同じ
  assert make10_tier.count([3, 7, 1, 1]) == 61
  assert make10_tier.count([1, 1, 3, 7]) == 61
  // 分数が必要な組は解が1つだけ(難)
  assert make10_tier.count([1, 1, 5, 8]) == 1
  assert make10_tier.tier_of(make10_tier.count([1, 1, 5, 8])) == 2
}

pub fn tier_of_test() {
  assert make10_tier.tier_of(0) == -1
  assert make10_tier.tier_of(1) == 2
  assert make10_tier.tier_of(defs.m10_tier_hard_max) == 2
  assert make10_tier.tier_of(defs.m10_tier_hard_max + 1) == 1
  assert make10_tier.tier_of(defs.m10_tier_easy_min - 1) == 1
  assert make10_tier.tier_of(defs.m10_tier_easy_min) == 0
}

pub fn tiers_not_empty_test() {
  assert list.length(make10_tier_table.easy) > 50
  assert list.length(make10_tier_table.mid) > 50
  assert list.length(make10_tier_table.hard) > 50
  // 解けた 447 組を過不足なく3つに分けている
  assert list.length(make10_tier_table.easy)
    + list.length(make10_tier_table.mid)
    + list.length(make10_tier_table.hard)
    == 447
}

/// 全 495 組を Gleam の count で数え直し、JS 生成器が作った表と一致することを確かめる
pub fn table_matches_recount_test() {
  let all =
    list.flat_map(util.seq(1, 10), fn(a) {
      list.flat_map(util.seq(a, 10), fn(b) {
        list.flat_map(util.seq(b, 10), fn(c) {
          list.map(util.seq(c, 10), fn(d) { a * 1000 + b * 100 + c * 10 + d })
        })
      })
    })
  assert list.length(all) == 495
  list.each(all, fn(k) {
    let t = make10_tier.tier_of(make10_tier.count(make10_tier.nums_of_key(k)))
    case t {
      -1 -> {
        assert !list.contains(make10_tier_table.easy, k)
        assert !list.contains(make10_tier_table.mid, k)
        assert !list.contains(make10_tier_table.hard, k)
      }
      _ -> {
        assert list.contains(make10_tier.keys(t), k)
          || { panic as { "表と不一致 " <> int.to_string(k) } }
      }
    }
  })
}

/// 出題: 2人とも解ける問題で、数は1〜9、段階の表に載っている組。同じ seed なら同じ
pub fn new_round_test() {
  let last =
    list.fold(util.seq(0, 300), 7, fn(seed, _) {
      let d = make10_tier.new_round(seed)
      assert d.tier >= 0 && d.tier < defs.m10_tiers
      list.each([#(d.nums.0, d.answer.0), #(d.nums.1, d.answer.1)], fn(p) {
        let #(nums, ans) = p
        assert list.length(nums) == 4
        assert list.all(nums, fn(n) { n >= 1 && n <= 9 })
        assert make10_logic.replay(nums, ans) |> result.map(make10_logic.is_ten)
          == Ok(True)
        let key = case list.sort(nums, int.compare) {
          [a, b, c, e] -> a * 1000 + b * 100 + c * 10 + e
          _ -> 0
        }
        assert list.contains(make10_tier.keys(d.tier), key)
      })
      d.seed
    })
  assert last != 7
  assert make10_tier.new_round(5) == make10_tier.new_round(5)
}

/// 段階はおおむね等確率で出る(どの段階も 300 回のうち 60 回以上)
pub fn tier_spread_test() {
  let tiers =
    list.fold(util.seq(0, 300), #(11, []), fn(acc, _) {
      let d = make10_tier.new_round(acc.0)
      #(d.seed, [d.tier, ..acc.1])
    })
  list.each([0, 1, 2], fn(t) {
    assert list.count(tiers.1, fn(x) { x == t }) >= 60
  })
}
