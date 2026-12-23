import defs
import frac
import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/string
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import make10.{Playing, Reveal}
import make10_logic.{Merge}
import make10_view
import minigame.{Outcome, Step}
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

// ---- 状態機械(S2) ----

fn fixed(now: Int) -> make10.State {
  let s = make10.init(1, now)
  let assert Ok(ans) = make10_logic.solve([3, 7, 1, 1])
  make10.State(..s, tier: 1, nums: #([3, 7, 1, 1], [3, 7, 1, 1]), answer: #(ans, ans))
}

/// 2人が別の問題(a: 3 7 1 1、b: 1 1 5 8)を持つ状態
fn separate(now: Int) -> make10.State {
  let s = fixed(now)
  let assert Ok(ans_b) = make10_logic.solve([1, 1, 5, 8])
  make10.State(..s, nums: #([3, 7, 1, 1], [1, 1, 5, 8]), answer: #(s.answer.0, ans_b))
}

/// 1問で決着する状態(判定そのものの確認用。既定の need は defs.m10_need = 2)
fn one(s: make10.State) -> make10.State {
  make10.State(..s, need: 1)
}

const good = "[{\"a\":0,\"o\":\"+\",\"b\":1},{\"a\":0,\"o\":\"*\",\"b\":1},{\"a\":0,\"o\":\"*\",\"b\":1}]"

const eleven = "[{\"a\":0,\"o\":\"+\",\"b\":1},{\"a\":0,\"o\":\"+\",\"b\":1},{\"a\":0,\"o\":\"+\",\"b\":1}]"

fn steps(s: make10.State, side: Int, n: Int, ms: String, now: Int) -> minigame.Step(make10.State) {
  let assert Ok(d) =
    json.parse("{\"op\":\"steps\",\"n\":" <> int.to_string(n) <> ",\"steps\":" <> ms <> "}", decode.dynamic)
  make10.input(s, side, d, now)
}

fn pass(s: make10.State, side: Int, now: Int) -> minigame.Step(make10.State) {
  let assert Ok(d) = json.parse("{\"op\":\"pass\",\"n\":1}", decode.dynamic)
  make10.input(s, side, d, now)
}

pub fn correct_answer_wins_test() {
  let Step(s, cues, res) = steps(one(fixed(0)), 0, 1, good, 1000)
  assert s.phase == Reveal
  assert s.wins == #(1, 0)
  assert res == None
  assert s.decided == Some(Outcome(0, "played", #(1, 0)))
  assert list.length(cues) == 1
  let assert Some(r) = s.shown
  assert r.result == "a" && r.exprs.0 == "(3 + 7) × (1 × 1)"
  // 公開のあと、時間が来れば試合の結果が返る
  let Step(_, _, res2) = make10.tick(s, 1000 + defs.m10_reveal_hold_ms)
  assert res2 == Some(Outcome(0, "played", #(1, 0)))
}

pub fn first_arrival_wins_test() {
  let Step(s, _, _) = steps(one(fixed(0)), 1, 1, good, 1000)
  // 後から届いた a の正解は、公開中なので無視される
  let Step(s2, cues, _) = steps(s, 0, 1, good, 1001)
  assert s2.wins == #(0, 1)
  assert cues == []
  assert s2.decided == Some(Outcome(1, "played", #(0, 1)))
}

/// 既定は HP 2(2先取): 1問取っても試合は続き(status=revealing)、公開のあと次の問題へ。2問目で決着(status=done)
pub fn first_to_two_test() {
  assert defs.m10_need == 2
  let s0 = make10.init(1, 0)
  assert s0.need == 2 && make10.hp(s0) == #(2, 2)
  let Step(s1, _, res1) = steps(fixed(0), 0, 1, good, 1000)
  assert s1.wins == #(1, 0) && s1.decided == None && res1 == None
  // 当てた側(a)の HP は変わらず、相手(b)の HP が1減る
  assert make10.hp(s1) == #(2, 1)
  assert string.contains(json.to_string(make10_view.view(s1, Some(0))), "\"status\":\"revealing\"")
  // 公開が終わると次の問題(n=2、勝ち数は持ち越し、記録は空)
  let Step(s2, _, res2) = make10.tick(s1, 1000 + defs.m10_reveal_hold_ms)
  assert res2 == None && s2.phase == Playing && s2.n == 2 && s2.wins == #(1, 0)
  assert s2.merges == #([], [])
  // 2問取ると決着
  let s3 = make10.State(..s2, nums: #([3, 7, 1, 1], [3, 7, 1, 1]), answer: s1.answer)
  let Step(s4, _, _) = steps(s3, 0, 2, good, 9000)
  assert s4.wins == #(2, 0) && s4.decided == Some(Outcome(0, "played", #(2, 0)))
  assert make10.hp(s4) == #(2, 0)
  assert string.contains(json.to_string(make10_view.view(s4, Some(1))), "\"status\":\"done\"")
}

pub fn wrong_answer_does_not_win_test() {
  let Step(s, cues, _) = steps(fixed(0), 0, 1, eleven, 1000)
  assert s.phase == Playing && s.wins == #(0, 0) && cues == []
  assert list.length(s.merges.0) == 3
  // 不正(ゼロ割・範囲外)は記録を置き換えない
  let Step(s2, _, _) = steps(s, 0, 1, "[{\"a\":0,\"o\":\"+\",\"b\":9}]", 1001)
  assert s2.merges == s.merges
  // 正しい記録で置き換えれば取れる(冪等・やり直し)
  let Step(s3, _, _) = steps(s2, 0, 1, good, 1002)
  assert s3.phase == Reveal
}

pub fn ignored_inputs_test() {
  // 古い n
  let Step(s, _, _) = steps(fixed(0), 0, 7, good, 1000)
  assert s.phase == Playing
  // paused
  let Step(s2, _, _) = steps(make10.pause(fixed(0), True, 500), 0, 1, good, 1000)
  assert s2.phase == Playing && s2.merges == #([], [])
  // pass 済み
  let Step(p, _, _) = pass(fixed(0), 0, 100)
  assert p.passed == #(True, False)
  let Step(s3, _, _) = steps(p, 0, 1, good, 1000)
  assert s3.phase == Playing
  // 壊れた入力
  let assert Ok(d) = json.parse("{\"op\":\"steps\"}", decode.dynamic)
  assert make10.input(fixed(0), 0, d, 1).state == fixed(0)
}

pub fn both_pass_is_timeout_test() {
  let Step(p, _, _) = pass(fixed(0), 0, 100)
  let Step(s, cues, res) = pass(p, 1, 200)
  assert s.phase == Reveal && s.timeouts == 1 && s.decided == None && res == None
  let assert Some(r) = s.shown
  assert r.result == "timeout"
  assert list.length(cues) == 1
}

pub fn timeout_replaces_problem_then_coin_test() {
  let s0 = fixed(0)
  let Step(s1, _, _) = make10.tick(s0, s0.until)
  assert s1.phase == Reveal && s1.timeouts == 1 && s1.decided == None
  // 公開が終わると問題が替わる
  let t1 = s1.until
  let Step(s2, _, res) = make10.tick(s1, t1)
  assert res == None && s2.phase == Playing && s2.n == 2
  assert s2.merges == #([], []) && s2.passed == #(False, False)
  assert s2.until == t1 + s2.move_ms && s2.started == t1
  // 連続2回目の時間切れでコイン
  let Step(s3, _, _) = make10.tick(s2, s2.until)
  let assert Some(Outcome(k, "coin", _)) = s3.decided
  assert k == 0 || k == 1
  assert s3.wins == #(0, 0)
  // 解けた問題があれば連続は切れる
  let Step(w, _, _) = steps(s2, 0, 2, answer_json(s2, 0), t1 + 5)
  assert w.timeouts == 0
}

fn answer_json(s: make10.State, side: Int) -> String {
  json.to_string(
    json.array(make10.get(s.answer, side), fn(m: make10_logic.Merge) {
      json.object([#("a", json.int(m.a)), #("o", json.string(m.op)), #("b", json.int(m.b))])
    }),
  )
}

pub fn pause_freezes_deadline_test() {
  let s0 = fixed(0)
  let p = make10.pause(s0, True, 10_000)
  assert p.paused && p.remaining == s0.until - 10_000
  // 止まっている間は時間切れにならない
  let Step(p2, _, _) = make10.tick(p, s0.until + 100_000)
  assert p2.phase == Playing
  let r = make10.pause(p, False, 70_000)
  assert !r.paused
  assert r.until == 70_000 + p.remaining
  assert r.started == 60_000
}

/// 答えが出ない: Playing の間は expr が null で、答えの式の文字列が JSON のどこにも無い。公開後は出る
pub fn answer_never_leaks_test() {
  let s = one(fixed(0))
  let sb = one(separate(0))
  let secrets = [
    make10_logic.expr(sb.nums.0, sb.answer.0),
    make10_logic.expr(sb.nums.1, sb.answer.1),
  ]
  assert list.all(secrets, fn(x) { x != "" })
  list.each([Some(0), Some(1), None], fn(side) {
    let j = json.to_string(make10_view.view(sb, side))
    assert string.contains(j, "\"expr\":null")
    list.each(secrets, fn(secret) { assert !string.contains(j, secret) })
  })
  // 自分の記録が出るのは本人だけ
  let Step(m, _, _) = steps(s, 0, 1, eleven, 10)
  assert string.contains(json.to_string(make10_view.view(m, Some(0))), "\"mine\":[{")
  assert string.contains(json.to_string(make10_view.view(m, Some(1))), "\"mine\":[]")
  assert string.contains(json.to_string(make10_view.view(m, None)), "\"mine\":null")
  // 進み具合は誰にも見える(回数だけ)
  assert string.contains(json.to_string(make10_view.view(m, None)), "\"progress\":[3,0]")
  // 公開後は出る
  let Step(r, _, _) = steps(s, 0, 1, good, 20)
  let shown = json.to_string(make10_view.view(r, Some(1)))
  assert string.contains(shown, "(3 + 7) × (1 × 1)")
  assert string.contains(shown, "\"status\":\"done\"")
}

pub fn bot_moves_through_stages_test() {
  let s0 = fixed(0)
  let Step(s1, _, _) = make10.bot_move(s0, 1, 100)
  assert list.length(s1.merges.1) == 1
  let Step(s2, _, _) = make10.bot_move(s1, 1, 200)
  assert list.length(s2.merges.1) == 2
  let Step(s3, _, _) = make10.bot_move(s2, 1, 300)
  assert s3.phase == Reveal && s3.wins == #(0, 1)
}

pub fn log_after_play_test() {
  let Step(s, _, _) = steps(fixed(0), 0, 1, good, 1)
  let assert [one] = make10_view.log_json(s)
  let j = json.to_string(one)
  assert string.contains(j, "\"nums\":[[3,7,1,1],[3,7,1,1]]")
  assert string.contains(j, "\"result\":\"a\"") && string.contains(j, "\"tier\":1")
}

// ---- 対戦場面(別々の問題・玉・HP) ----

/// 別々の問題: 自分の問題で判定する。b の記録は b の問題(1 1 5 8)に対して再生される
pub fn separate_problems_test() {
  let s = one(separate(0))
  // a の正解の記録を b が送っても、b の問題(1 1 5 8)では 10 にならないので勝たない
  let Step(wrong, cues, _) = steps(s, 1, 1, good, 100)
  assert wrong.phase == Playing && cues == []
  // b は b の答えで取れる
  let Step(w, _, _) = steps(s, 1, 1, answer_json(s, 1), 100)
  assert w.phase == Reveal && w.wins == #(0, 1)
  let assert Some(r) = w.shown
  assert r.result == "b" && r.exprs.0 == "8 ÷ (1 − (1 ÷ 5))"
}

/// 観戦者・相手にも「いまの玉」が見え、合体すると減る。式は載らない。問題は本人のもの
pub fn orbs_and_hp_view_test() {
  let s = separate(0)
  let Step(m, _, _) = steps(s, 1, 1, "[{\"a\":0,\"o\":\"+\",\"b\":1}]", 10)
  let a_view = json.to_string(make10_view.view(m, Some(0)))
  let b_view = json.to_string(make10_view.view(m, Some(1)))
  let w_view = json.to_string(make10_view.view(m, None))
  assert string.contains(a_view, "\"orbs\":[[\"3\",\"7\",\"1\",\"1\"],[\"5\",\"8\",\"2\"]]")
  assert string.contains(w_view, "\"orbs\":[[\"3\",\"7\",\"1\",\"1\"],[\"5\",\"8\",\"2\"]]")
  // nums は自分の問題(観戦者は a 側)
  assert string.contains(a_view, "\"nums\":[3,7,1,1]")
  assert string.contains(b_view, "\"nums\":[1,1,5,8]")
  assert string.contains(w_view, "\"nums\":[3,7,1,1]")
  assert string.contains(a_view, "\"hp\":[2,2]") && string.contains(a_view, "\"tier\":1")
  // 10 が相手に当たる: b が解くと a の HP が減る。公開中の view はもう減っている
  let Step(w, _, _) = steps(s, 1, 1, answer_json(s, 1), 20)
  let j = json.to_string(make10_view.view(w, Some(0)))
  assert string.contains(j, "\"hp\":[1,2]") && string.contains(j, "\"orbs\":[[\"3\",\"7\",\"1\",\"1\"],[\"10\"]]")
}

/// reveal の cue に hp と tier が載る
pub fn reveal_cue_has_hp_test() {
  let Step(_, cues, _) = steps(fixed(0), 0, 1, good, 1000)
  let assert [minigame.Cue("reveal", data)] = cues
  let j = json.to_string(json.object(data))
  assert string.contains(j, "\"hp\":[2,1]") && string.contains(j, "\"tier\":1")
  assert string.contains(j, "\"result\":\"a\"")
}

/// 解けた後は2人に新しい問題が配られ、段階は2人とも同じ。時間切れの expr は自分の問題の例
pub fn next_round_redeals_test() {
  let Step(s1, _, _) = steps(fixed(0), 0, 1, good, 1000)
  let Step(s2, _, _) = make10.tick(s1, 1000 + defs.m10_reveal_hold_ms)
  assert s2.phase == Playing && s2.n == 2
  assert s2.tier >= 0 && s2.tier < defs.m10_tiers
  let #(na, nb) = s2.nums
  assert make10_logic.replay(na, s2.answer.0) |> result.map(make10_logic.is_ten) == Ok(True)
  assert make10_logic.replay(nb, s2.answer.1) |> result.map(make10_logic.is_ten) == Ok(True)
  // 時間切れ: 各自の答えの例。a が見ると a の例、b が見ると b の例
  let t = separate(0)
  let Step(to, _, _) = make10.tick(t, t.until)
  let ea = make10_logic.expr(t.nums.0, t.answer.0)
  let eb = make10_logic.expr(t.nums.1, t.answer.1)
  assert ea != eb
  assert string.contains(json.to_string(make10_view.view(to, Some(0))), ea)
  assert string.contains(json.to_string(make10_view.view(to, Some(1))), eb)
}
