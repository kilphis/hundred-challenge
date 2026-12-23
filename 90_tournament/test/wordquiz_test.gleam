//// 単語クイズ: 帳の読み込み・誤答の作り方・袋と窓。テストは組み込みの練習帳と自作の小さな帳だけを使う
//// (授業資料の data/ には依存しない)。

import deck.{Deck, Word}
import gleam/list
import gleam/set
import gleam/string
import quiz.{Def2En, En2Ja, Ja2En}
import gleam/result
import simplifile
import util

fn mk(id: String, pos: String, def: String, ja: String) -> deck.Word {
  Word(id, id, pos, deck.group_of(pos), "", def, ja, deck.split_ja(ja))
}

fn forms() -> List(quiz.Form) {
  [En2Ja, Ja2En, Def2En]
}

// ---- 帳 ----

pub fn sample_loads_test() {
  let d = deck.sample()
  assert list.length(d.words) >= 6
  assert list.all(d.words, fn(w) { w.id != "" && w.ja != "" && w.ja_list != [] })
}

const good = "[{\"id\":\"a\",\"word\":\"A\",\"ja\":\"あ、い\",\"pos\":\"n.\"},{\"id\":\"b\",\"word\":\"B\",\"ja\":\"ば\"},{\"id\":\"c\",\"word\":\"C\",\"ja\":\"し\"},{\"id\":\"d\",\"word\":\"D\",\"ja\":\"で\"},{\"id\":\"e\",\"word\":\"E\",\"ja\":\"え\"},{\"id\":\"f\",\"word\":\"F\",\"ja\":\"ふ\"}]"

pub fn parse_test() {
  let assert Ok(d) = deck.parse("t", "t", good)
  assert list.length(d.words) == 6
  // ipa・def_en・pos_group・ja_list が無くても読める(補われる)
  let assert [a, ..] = d.words
  assert a.ipa == "" && a.def_en == "" && a.pos_group == "noun"
  assert a.ja_list == ["あ", "い"]
  // def_en が空の語は定義の形式の種に入らない
  assert quiz.pairs(d, [Def2En]) == []
  assert list.length(quiz.pairs(d, [En2Ja, Ja2En])) == 12
}

pub fn parse_errors_test() {
  // 語数不足
  let assert Error(_) = deck.parse("t", "t", "[{\"id\":\"a\",\"word\":\"A\",\"ja\":\"あ\"}]")
  // 必須欄(ja)が無い・空
  let assert Error(_) = deck.parse("t", "t", string.replace(good, "\"ja\":\"ば\"", "\"x\":1"))
  let assert Error(_) = deck.parse("t", "t", string.replace(good, "\"ja\":\"ば\"", "\"ja\":\"\""))
  let assert Error(_) = deck.parse("t", "t", "not json")
}

pub fn split_ja_test() {
  assert deck.split_ja("効率的な、能率的な") == ["効率的な", "能率的な"]
  assert deck.split_ja("機能（働き、作用）、役目") == ["機能（働き、作用）", "役目"]
}

pub fn find_falls_back_test() {
  assert deck.find("nothing-like-this").id == deck.sample_id
}

// ---- 誤答 ----

pub fn choices_ok_test() {
  let d = deck.sample()
  list.each(quiz.pairs(d, forms()), fn(p) {
    list.each([1, 7, 99], fn(seed) {
      let #(q, _) = quiz.make(d, p, seed)
      assert list.length(q.choices) == 4
      // 重複なし・正解が1つだけ
      assert set.size(set.from_list(q.choices)) == 4
      let right = case q.form {
        En2Ja -> p.0.ja
        _ -> p.0.word
      }
      assert list.count(q.choices, fn(c) { c == right }) == 1
      assert util.at(q.choices, q.answer) == Ok(right)
    })
  })
}

pub fn deterministic_test() {
  let d = deck.sample()
  let assert [p, ..] = quiz.pairs(d, forms())
  assert quiz.make(d, p, 5) == quiz.make(d, p, 5)
}

pub fn def_blanks_answer_test() {
  let d = deck.sample()
  list.each(quiz.pairs(d, [Def2En]), fn(p) {
    let #(q, _) = quiz.make(d, p, 3)
    assert !string.contains(string.lowercase(q.prompt), string.lowercase(p.0.word))
  })
  assert quiz.blank("The Complex plan is complex", "Complex") == "The ＿＿ plan is ＿＿"
}

pub fn same_pos_preferred_test() {
  // 名詞6・動詞4・形容詞2 の帳。動詞が答えなら、誤答は他の動詞(3つ)が先に選ばれる
  let d = deck.sample()
  let assert Ok(ans) = list.find(d.words, fn(w) { w.id == "borrow" })
  let #(ds, _) = quiz.distractors(d, ans, En2Ja, 11)
  assert list.length(ds) == 3
  assert list.all(ds, fn(w) { w.pos_group == "verb" })
}

pub fn exclusions_test() {
  // ① 同じ見出し ② 訳が互いに含む ③ 定義に他方の語が出る は、候補が足りる限り選ばれない
  let ans = mk("prove", "v.", "to show that something is true", "証明する")
  let dup = Word("prove2", "Prove", "n.", "noun", "", "", "証拠", ["証拠"])
  let ja_in = mk("proof", "n.", "a thing", "証明")
  let in_def = mk("true", "adj.", "right", "真の")
  let ok = list.map(["a", "b", "c", "d", "e"], fn(x) { mk("w" <> x, "v.", "x", "訳" <> x) })
  let d = Deck("t", "t", [ans, dup, ja_in, in_def, ..ok])
  list.each([1, 2, 3, 4, 5, 6, 7, 8], fn(seed) {
    let #(ds, _) = quiz.distractors(d, ans, En2Ja, seed)
    assert list.length(ds) == 3
    assert list.all(ds, fn(w) { w.id != "prove2" && w.id != "proof" && w.id != "true" })
  })
}

pub fn relax_small_deck_test() {
  // 候補がちょうど3つ(うち1つは訳が含み合う)でも、緩めて3つ揃える
  let ans = mk("a", "n.", "", "証明する")
  let d = Deck("t", "t", [ans, mk("b", "n.", "", "証明"), mk("c", "n.", "", "ほか"), mk("d", "n.", "", "べつ")])
  let #(ds, _) = quiz.distractors(d, ans, En2Ja, 3)
  assert list.length(ds) == 3
}

// ---- 袋と窓 ----

pub fn bag_test() {
  let d = deck.sample()
  let b = quiz.bag(d, forms(), 42)
  assert b == quiz.bag(d, forms(), 42)
  assert b != quiz.bag(d, forms(), 43)
  assert list.length(b) == list.length(quiz.pairs(d, forms()))
}

pub fn window_test() {
  let d = deck.sample()
  let b = quiz.bag(d, forms(), 42)
  let w0 = quiz.window(b, 0, 5)
  let w1 = quiz.window(b, 1, 5)
  assert w0 == b
  assert list.take(w1, 3) == list.take(list.drop(b, 5), 3)
  assert list.length(w1) == list.length(b)
}

/// 1試合の中で、同じ語を2回出さない(語が尽きるまで)
pub fn next_no_repeat_word_test() {
  let d = deck.sample()
  let b = quiz.bag(d, forms(), 9)
  let n = list.length(d.words)
  let ids = take_ids(b, b, [], n, [])
  assert list.length(ids) == n
  assert set.size(set.from_list(ids)) == n
}

fn take_ids(rest, all, used, left, acc) {
  case left {
    0 -> list.reverse(acc)
    _ -> {
      let assert Ok(#(p, rest2, used2)) = quiz.next(rest, all, used)
      take_ids(rest2, all, used2, left - 1, [p.0.id, ..acc])
    }
  }
}

/// 語が尽きたら既出を忘れて続く(止まらない)
pub fn next_wraps_test() {
  let d = deck.sample()
  let b = quiz.bag(d, forms(), 9)
  let ids = take_ids(b, b, [], list.length(d.words) * 2 + 3, [])
  assert list.length(ids) == list.length(d.words) * 2 + 3
}

/// 袋の長さ以内なら、試合の窓(1試合 5 問)は重ならない
pub fn windows_disjoint_test() {
  let d = deck.sample()
  let b = quiz.bag(d, forms(), 77)
  let slots = list.length(b) / 5
  let keys =
    util.seq(0, slots)
    |> list.flat_map(fn(s) { quiz.window(b, s, 5) |> list.take(5) |> list.map(fn(p) { #(p.0.id, quiz.form_name(p.1)) }) })
  assert set.size(set.from_list(keys)) == list.length(keys)
}

/// 手元に授業の帳(data/)があるときだけ: 全語×全形式の問題が作れる。6-1 と 6-2 を合わせた帳でも(無ければ何もしない)
pub fn real_deck_if_present_test() {
  let read = fn(f) {
    case simplifile.read("data/" <> f) {
      Ok(t) -> result.replace_error(deck.parse_words(t), Nil)
      Error(_) -> Error(Nil)
    }
  }
  case read("unit6_1.json"), read("unit6_2.json"), read("unit7_1.json") {
    Ok(a), Ok(b), Ok(c) -> {
      let assert Ok(d) = deck.make("all", "all", list.flatten([a, b, c]))
      list.each(quiz.pairs(d, forms()), fn(p) {
        let #(q, _) = quiz.make(d, p, 5)
        assert set.size(set.from_list(q.choices)) == 4
        assert list.length(q.choices) == 4
      })
    }
    _, _, _ -> Nil
  }
}

/// 帳を合わせる(files)と id の重なりは連番で区別され、語数は足し算になる
pub fn merge_decks_test() {
  let assert Ok(a) = deck.parse_words(good)
  let assert Ok(d) = deck.make("m", "m", list.append(a, a))
  assert list.length(d.words) == 12
  let ids = list.map(d.words, fn(w) { w.id })
  assert set.size(set.from_list(ids)) == 12
  assert list.contains(ids, "a-2")
  let assert Error(_) = deck.make("m", "m", list.take(a, 3))
}

/// ロビーの出題形式: 選んだ形式だけ。mix・知らない値は混ぜる。定義が無い帳で「定義→英」を選んでも混ぜる(遊べないので)
pub fn forms_for_test() {
  let d = deck.sample()
  assert quiz.forms_for(d, "en2ja") == [En2Ja]
  assert quiz.forms_for(d, "ja2en") == [Ja2En]
  assert quiz.forms_for(d, "def2en") == [Def2En]
  assert quiz.forms_for(d, "mix") == quiz.default_forms()
  assert quiz.forms_for(d, "zzz") == quiz.default_forms()
  let nodef =
    list.map(["a", "b", "c", "d", "e", "f", "g"], fn(i) { mk(i, "n.", "", "訳" <> i) })
  let assert Ok(d2) = deck.make("nd", "nd", nodef)
  assert !quiz.usable(d2, Def2En) && quiz.usable(d2, En2Ja)
  assert quiz.forms_for(d2, "def2en") == quiz.default_forms()
  assert list.length(quiz.pairs(d2, quiz.default_forms())) == 14
}
