//// 単語クイズの部品: 早押し・お手つき・点なし・コイン・pause・答えが出ない・ボット。
//// 帳は組み込みの練習帳(opts で固定)。

import defs
import gleam/dict
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import minigame.{Ctx}
import quiz
import util
import wordquiz.{type State, Playing, Reveal}
import wordquiz_view

fn ctx(seed: Int, slot: Int) -> minigame.Ctx {
  Ctx(seed, 0, 123, slot, dict.from_list([#("deck", "sample")]))
}

fn start() -> State {
  wordquiz.init(ctx(5, 0))
}

fn dyn(s: String) -> decode.Dynamic {
  let assert Ok(d) = json.parse(s, decode.dynamic)
  d
}

/// now は「回答が開いてから(予告帯が消えてから)の ms」
fn pick(s: State, side: Int, i: Int, now: Int) -> minigame.Step(State) {
  wordquiz.input(s, side, dyn("{\"op\":\"pick\",\"n\":" <> string.inspect(s.n) <> ",\"i\":" <> string.inspect(i) <> "}"), s.started + now)
}

fn wrong(s: State) -> Int {
  case s.q.answer {
    0 -> 1
    _ -> 0
  }
}

fn view_str(s: State, side: option.Option(Int)) -> String {
  json.to_string(wordquiz_view.view(s, side))
}

pub fn first_correct_wins_test() {
  let s = start()
  let st = pick(s, 1, s.q.answer, 2400)
  assert st.state.phase == Reveal
  assert st.state.wins == #(0, 1)
  assert st.state.decided == None
  assert list.length(st.cues) == 1
  let assert Some(r) = st.state.shown
  assert r.result == "b" && r.ms == Some(2400)
}

/// 同時(続けて処理)では先の入力だけが取る。後の pick は公開中なので無視
pub fn simultaneous_first_wins_test() {
  let s = start()
  let a = pick(s, 0, s.q.answer, 1000).state
  let b = wordquiz.input(a, 1, dyn("{\"op\":\"pick\",\"i\":" <> string.inspect(s.q.answer) <> "}"), 1000)
  assert b.state.wins == #(1, 0)
  assert b.cues == []
}

pub fn foul_locks_self_only_test() {
  let s = start()
  let a = pick(s, 0, wrong(s), 500).state
  assert a.foul == #(True, False)
  assert a.phase == Playing
  // ロック後は正解を押しても無視
  let again = pick(a, 0, a.q.answer, 600).state
  assert again.phase == Playing && again.wins == #(0, 0)
  // 相手は押せる。相手が正解すれば相手の1点
  let b = pick(a, 1, a.q.answer, 900).state
  assert b.wins == #(0, 1)
}

pub fn both_foul_is_void_test() {
  let s = start()
  let a = pick(s, 0, wrong(s), 500).state
  let b = pick(a, 1, wrong(s), 700)
  assert b.state.phase == Reveal
  assert b.state.wins == #(0, 0) && b.state.voids == 1
  let assert Some(r) = b.state.shown
  assert r.result == "timeout"
  // 公開を見せ終わったら新しい問題(n が増える)
  let t = b.state.until
  let nx = wordquiz.tick(b.state, t).state
  assert nx.phase == Playing && nx.n == 2
  assert nx.foul == #(False, False) && nx.mine == #(None, None)
}

pub fn ignored_inputs_test() {
  let s = start()
  // 古い n・範囲外・負・知らない op
  assert wordquiz.input(s, 0, dyn("{\"op\":\"pick\",\"n\":9,\"i\":0}"), 1).state == s
  assert pick(s, 0, 4, 1).state == s
  assert pick(s, 0, -1, 1).state == s
  assert wordquiz.input(s, 0, dyn("{\"op\":\"lock\",\"i\":0}"), 1).state == s
  assert wordquiz.input(s, 0, dyn("{\"x\":1}"), 1).state == s
  // pause 中
  let p = wordquiz.pause(s, True, 100)
  assert pick(p, 0, s.q.answer, 200).state == p
}

pub fn timeout_and_coin_test() {
  let s = start()
  // 時間切れで点なし → 次の問題
  assert wordquiz.tick(s, s.until - 1).state == s
  let v1 = wordquiz.tick(s, s.until).state
  assert v1.phase == Reveal && v1.voids == 1
  let n2 = wordquiz.tick(v1, v1.until).state
  assert n2.n == 2 && n2.phase == Playing
  // 連続で wq_void_cap(3)回: 3回目でコイン(a か b)
  let v2 = wordquiz.tick(n2, n2.until).state
  let n3 = wordquiz.tick(v2, v2.until).state
  let v3 = wordquiz.tick(n3, n3.until).state
  assert v3.voids == 3 && v3.decided != None
  let end = wordquiz.tick(v3, v3.until)
  let assert Some(o) = end.result
  assert o.reason == "coin" && { o.winner == 0 || o.winner == 1 }
}

pub fn voids_reset_on_point_test() {
  let s = start()
  let v = wordquiz.tick(s, s.until).state
  let n = wordquiz.tick(v, v.until).state
  let got = pick(n, 0, n.q.answer, 100).state
  assert got.voids == 0
}

pub fn first_to_need_wins_match_test() {
  let play = fn(s: State, side: Int) {
    let r = pick(s, side, s.q.answer, 1500).state
    wordquiz.tick(r, r.until).state
  }
  let s1 = play(start(), 0)
  let s2 = play(s1, 1)
  let s3 = play(s2, 0)
  assert s3.wins == #(2, 1) && s3.phase == Playing
  let fin = pick(s3, 0, s3.q.answer, 900)
  assert fin.state.decided != None
  let end = wordquiz.tick(fin.state, fin.state.until)
  let assert Some(o) = end.result
  assert o.winner == 0 && o.reason == "played" && o.score == #(3, 1)
}

pub fn pause_test() {
  let s = start()
  let p = wordquiz.pause(s, True, 4000)
  assert p.remaining == s.until - 4000
  // 止まっている間は締切が来ない
  assert wordquiz.tick(p, s.until + 100_000).state == p
  let r = wordquiz.pause(p, False, 50_000)
  assert r.until == 50_000 + p.remaining
  assert r.started == s.started + 46_000
}

pub fn no_leak_before_reveal_test() {
  let s = start()
  list.each([Some(0), Some(1), None], fn(side) {
    let v = view_str(s, side)
    assert string.contains(v, "\"answer\":null")
    assert string.contains(v, "\"word\":null")
    assert string.contains(v, "\"result\":null")
    assert string.contains(v, "\"status\":\"playing\"")
  })
  // 2人と観戦で選択肢の並びが同じ
  let ch = fn(side) {
    let assert Ok(d) = json.parse(view_str(s, side), decode.at(["choices"], decode.list(decode.string)))
    d
  }
  assert ch(Some(0)) == ch(Some(1)) && ch(Some(0)) == ch(None)
  // mine は本人だけ
  let a = pick(s, 0, wrong(s), 100).state
  assert string.contains(view_str(a, Some(0)), "\"mine\":" <> string.inspect(wrong(s)))
  assert string.contains(view_str(a, Some(1)), "\"mine\":null")
  assert string.contains(view_str(a, None), "\"mine\":null")
  assert string.contains(view_str(a, None), "\"foul\":[true,false]")
  // 公開後は出る
  let r = pick(a, 1, a.q.answer, 300).state
  let v = view_str(r, None)
  assert string.contains(v, "\"answer\":" <> string.inspect(a.q.answer))
  assert string.contains(v, "\"result\":\"b\"")
  assert !string.contains(v, "\"word\":null")
}

/// 同じ seed なら同じ問題。slot が違うと(袋の窓が違うので)別の問題から始まる
pub fn deterministic_test() {
  assert wordquiz.init(ctx(5, 0)) == wordquiz.init(ctx(5, 0))
  let q0 = wordquiz.init(ctx(5, 0)).q
  let q1 = wordquiz.init(ctx(5, 1)).q
  assert q0 != q1
}

pub fn bot_test() {
  let s = start()
  let assert Ok(plan) = wordquiz.bot_plan(s, 1)
  assert plan.stages == 1 && plan.n == 1
  // ボットが誤答するとロックされ、もう動かない
  let wrongs =
    util.seq(1, 41)
    |> list.map(fn(seed) { wordquiz.bot_move(wordquiz.init(ctx(seed, 0)), 1, 5000).state })
    |> list.filter(fn(x) { x.phase == Playing })
  assert wrongs != []
  list.each(wrongs, fn(x) {
    assert x.foul.1
    assert wordquiz.bot_plan(x, 1) == Error(Nil)
  })
  // 正解で公開に進む
  let hits =
    util.seq(1, 41)
    |> list.filter(fn(seed) { wordquiz.bot_move(wordquiz.init(ctx(seed, 0)), 1, 5000).state.phase == Reveal })
  assert list.length(hits) > 10
  // 公開中・切断中は計画なし
  assert wordquiz.bot_plan(wordquiz.pause(s, True, 1), 1) == Error(Nil)
}

pub fn log_test() {
  let s = start()
  let a = pick(s, 0, s.q.answer, 2410).state
  let assert [j] = wordquiz_view.log_json(a)
  let t = json.to_string(j)
  assert string.contains(t, "\"result\":\"a\"") && string.contains(t, "\"ms\":2410")
}

/// 予告帯の間は押せない(制限時間は帯が消えてから数える)。帯が消えた瞬間から押せる
pub fn intro_blocks_input_test() {
  let s = start()
  assert s.started == defs.wq_intro_ms && s.until == defs.wq_intro_ms + quiz.move_ms(s.q.form)
  let early = pick(s, 0, s.q.answer, -1)
  assert early.state == s && early.cues == []
  assert pick(s, 1, wrong(s), -500).state == s
  assert pick(s, 0, s.q.answer, 0).state.phase == Reveal
  // 締切は帯のあとから数える: 開始から wq_move_ms 後ではまだ切れない
  assert wordquiz.tick(s, defs.wq_move_ms).state == s
  assert wordquiz.tick(s, s.until).state.phase == Reveal
  // 次の問題も同じ(帯 → 回答)
  let v = wordquiz.tick(s, s.until).state
  let n2 = wordquiz.tick(v, v.until).state
  assert n2.started == v.until + defs.wq_intro_ms
  assert pick(n2, 0, n2.q.answer, -1).state == n2
  // 全員に同じ startAt が見える
  list.each([Some(0), Some(1), None], fn(side) {
    assert string.contains(view_str(s, side), "\"startAt\":" <> string.inspect(defs.wq_intro_ms))
  })
}

/// 制限時間は形式ごと: 定義→英は長く、和→英・英→和は短い。view の totalMs も同じ。ボットの間合いも形式で変わる
pub fn move_ms_by_form_test() {
  assert defs.wq_move_def_ms > defs.wq_move_ms
  assert quiz.move_ms(quiz.Def2En) == defs.wq_move_def_ms
  assert quiz.move_ms(quiz.En2Ja) == defs.wq_move_ms && quiz.move_ms(quiz.Ja2En) == defs.wq_move_ms
  // 試合(slot)ごとに窓が違うので、slot を変えて全形式を通す。2問目(next_question)も同じ
  let forms =
    util.seq(1, 30)
    |> list.flat_map(fn(seed) {
      let s = wordquiz.init(ctx(seed, seed))
      let v = wordquiz.tick(s, s.until).state
      let n2 = wordquiz.tick(v, v.until).state
      list.map([s, n2], fn(x) {
        assert x.move_ms == quiz.move_ms(x.q.form)
        assert x.until == x.started + x.move_ms
        assert string.contains(view_str(x, None), "\"totalMs\":" <> string.inspect(x.move_ms))
        let assert Ok(plan) = wordquiz.bot_plan(x, 1)
        let #(lo, hi) = quiz.bot_range(x.q.form)
        assert plan.min_ms == lo && plan.max_ms == hi && hi < x.move_ms
        x.q.form
      })
    })
  assert list.contains(forms, quiz.Def2En) && list.contains(forms, quiz.En2Ja) && list.contains(forms, quiz.Ja2En)
}

/// 出題形式を1つに決めると、その試合の全問がその形式。制限時間もその形式の値
pub fn fixed_form_test() {
  list.each(["en2ja", "ja2en", "def2en"], fn(key) {
    list.each([0, 3, 7], fn(slot) {
      let s = wordquiz.init(Ctx(9, 0, 123, slot, dict.from_list([#("deck", "sample"), #("form", key)])))
      let v = wordquiz.tick(s, s.until).state
      let n2 = wordquiz.tick(v, v.until).state
      let v2 = wordquiz.tick(n2, n2.until).state
      let n3 = wordquiz.tick(v2, v2.until).state
      list.each([s, n2, n3], fn(x) {
        assert quiz.form_name(x.q.form) == key
        assert x.move_ms == quiz.move_ms(x.q.form)
      })
    })
  })
}
