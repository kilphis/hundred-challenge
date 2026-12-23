import bracket.{Done, Ready}
import gleam/list
import gleam/option.{None}
import gleam/string
import gleam/dynamic/decode
import gleam/json
import gleeunit
import minigame
import rps
import rps_view
import util

pub fn main() {
  gleeunit.main()
}

fn pids(n: Int) -> List(String) {
  util.seq(0, n) |> list.map(fn(i) { "p" <> string.inspect(i) })
}

pub fn order_test() {
  assert bracket.order(8) == [0, 7, 3, 4, 1, 6, 2, 5]
  assert bracket.order(2) == [0, 1]
  assert bracket.order(4) == [0, 3, 1, 2]
}

pub fn size_test() {
  assert bracket.size_for(2) == 2
  assert bracket.size_for(3) == 4
  assert bracket.size_for(8) == 8
  assert bracket.size_for(9) == 16
}

/// 全員が表に1回ずつ載り、不戦は B-N 個で、1つの試合に不戦が2つ入らない
pub fn shape_test() {
  list.each(util.seq(2, 33), fn(n) {
    let br = bracket.make(pids(n), 7 + n)
    let b = bracket.size_for(n)
    assert br.size == b
    let r0 = bracket.round_matches(br, 0)
    assert list.length(r0) == b / 2
    let byes = list.count(r0, fn(m) { m.reason == "bye" })
    assert byes == b - n
    assert list.all(r0, fn(m) { !{ m.a.from == "bye" && m.b.from == "bye" } })
    let seated =
      list.flat_map(r0, fn(m) { [m.a.pid, m.b.pid] })
      |> list.filter_map(fn(p) { option.to_result(p, Nil) })
    assert list.length(list.unique(seated)) == n
    assert list.length(br.matches) == b - 1
  })
}

fn play_all(br: bracket.Bracket, fuel: Int) -> bracket.Bracket {
  case fuel <= 0 {
    True -> br
    False ->
      case list.find(br.matches, fn(m) { m.state == Ready }) {
        Ok(m) -> play_all(bracket.finish(br, m.id, m.index % 2, "played"), fuel - 1)
        Error(_) -> br
      }
  }
}

/// 最後まで進めると、実戦は N-1 試合で、決勝の勝者が1人決まる
pub fn play_test() {
  list.each(util.seq(2, 33), fn(n) {
    let br = bracket.make(pids(n), 1000 + n) |> play_all(200)
    assert list.all(br.matches, fn(m) { m.state == Done })
    let played = list.count(br.matches, fn(m) { m.reason == "played" })
    assert played == n - 1
    let assert Ok(final_m) = list.last(br.matches)
    assert bracket.winner_pid(final_m) != None
  })
}

pub fn same_seed_same_bracket_test() {
  let a = bracket.make(pids(6), 42)
  let b = bracket.make(pids(6), 42)
  assert a == b
  let c = bracket.make(pids(6), 43)
  assert a != c
}

pub fn round_name_test() {
  assert bracket.round_name(2, 3) == "決勝"
  assert bracket.round_name(1, 3) == "準決勝"
  assert bracket.round_name(0, 3) == "準々決勝"
  assert bracket.round_name(0, 4) == "1回戦"
}

// ---- じゃんけん ----

fn dyn(s: String) -> decode.Dynamic {
  let assert Ok(d) = json.parse(s, decode.dynamic)
  d
}

fn pick_lock(s: rps.State, side: Int, hand: String, now: Int) -> rps.State {
  let st =
    rps.input(s, side, dyn("{\"op\":\"pick\",\"hand\":\"" <> hand <> "\"}"), now)
  rps.input(st.state, side, dyn("{\"op\":\"lock\"}"), now).state
}

pub fn rps_nine_combinations_test() {
  let hands = ["rock", "scissors", "paper"]
  let expect = fn(a: String, b: String) -> String {
    case a, b {
      "rock", "scissors" | "scissors", "paper" | "paper", "rock" -> "a"
      x, y if x == y -> "draw"
      _, _ -> "b"
    }
  }
  list.each(hands, fn(a) {
    list.each(hands, fn(b) {
      let s = rps.init(1, 0)
      let s1 = pick_lock(s, 0, a, 10)
      let s2 = pick_lock(s1, 1, b, 20)
      let assert option.Some(r) = s2.shown
      assert s2.phase == rps.Reveal
      assert r.result == expect(a, b)
    })
  })
}

/// 相手が決定するまで、view に自分以外の手は載らない。公開前の観戦にも載らない
pub fn rps_no_early_reveal_test() {
  let s = rps.init(1, 0)
  let s1 = pick_lock(s, 0, "rock", 10)
  let spec = json.to_string(rps_view.view(s1, option.None))
  let other = json.to_string(rps_view.view(s1, option.Some(1)))
  assert !string.contains(spec, "rock")
  assert !string.contains(other, "rock")
  let mine = json.to_string(rps_view.view(s1, option.Some(0)))
  assert string.contains(mine, "rock")
}

/// 時間切れ: 選んだ手で確定、何も選ばない側はおまかせ。3回続けると不戦敗
pub fn rps_timeout_and_forfeit_test() {
  let s0 = rps.init(5, 0)
  let s1 = pick_lock(s0, 0, "rock", 10)
  let step = rps.tick(s1, 99_999)
  assert step.state.phase == rps.Reveal
  let assert option.Some(r) = step.state.shown
  assert r.byauto == #(False, True)
  // 誰も操作しない出し直しをくり返す: あいこや勝ちで終わらなければ、いつか不戦敗が出る
  let final =
    list.fold(util.seq(0, 40), #(rps.init(9, 0), 0, option.None), fn(acc, i) {
      let #(st, t, res) = acc
      case res {
        option.Some(_) -> acc
        option.None -> {
          let t2 = t + 20_000 + i
          let s2 = rps.tick(st, t2).state
          let step = rps.tick(s2, t2 + 5000)
          #(step.state, t2 + 5000, step.result)
        }
      }
    })
  let assert option.Some(minigame.Outcome(_, _, _)) = final.2
}

/// 一時停止の間は時計が進まない。戻ると残り時間から続く
pub fn rps_pause_test() {
  let s = rps.init(3, 0)
  let p = rps.pause(s, True, 5000)
  assert rps.tick(p, 500_000).state.phase == rps.Choosing
  let r = rps.pause(p, False, 100_000)
  assert r.until == 100_000 + 7000
}
