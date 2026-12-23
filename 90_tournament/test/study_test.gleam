//// 待ち時間の単語学習: カード選び(除外・枚数・かぶりなし・JSON の形)

import deck
import gleam/list
import gleam/set
import gleam/string
import study

fn ids(cs: List(study.Card)) -> List(String) {
  list.map(cs, fn(c) { c.word })
}

pub fn pick_count_and_unique_test() {
  let d = deck.sample()
  let cs = study.pick_default(d, [], 7)
  assert list.length(cs) == 5
  assert set.size(set.from_list(ids(cs))) == 5
  // 帳より多く頼んでも、あるだけ
  assert list.length(study.pick(d, [], 7, 99)) == 12
}

pub fn pick_excludes_test() {
  let d = deck.sample()
  // 除外した語は、どの種でも出ない(いま出題中の語を渡す想定)
  list.each([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], fn(seed) {
    let cs = study.pick(d, ["library", "bridge"], seed, 12)
    assert list.length(cs) == 10
    assert !list.contains(ids(cs), "library") && !list.contains(ids(cs), "bridge")
  })
}

pub fn pick_excludes_same_head_test() {
  // 見出しが同じ別語義(commit / commit-2)は、片方を除けばもう片方も出ない
  let assert Ok(d) =
    deck.parse(
      "t",
      "t",
      "[{\"id\":\"commit\",\"word\":\"Commit\",\"ja\":\"約束する\"},{\"id\":\"commit-2\",\"word\":\"Commit\",\"ja\":\"犯す\"},"
      <> "{\"id\":\"a\",\"word\":\"a\",\"ja\":\"あ\"},{\"id\":\"b\",\"word\":\"b\",\"ja\":\"い\"},{\"id\":\"c\",\"word\":\"c\",\"ja\":\"う\"},"
      <> "{\"id\":\"d\",\"word\":\"d\",\"ja\":\"え\"},{\"id\":\"e\",\"word\":\"e\",\"ja\":\"お\"}]",
    )
  let cs = study.pick(d, ["commit-2"], 3, 10)
  assert list.length(cs) == 5
  assert !list.contains(ids(cs), "Commit")
}

pub fn pick_varies_by_seed_test() {
  let d = deck.sample()
  let lists = list.map([1, 2, 3, 4, 5, 6], fn(s) { ids(study.pick_default(d, [], s)) })
  assert list.length(list.unique(lists)) > 1
  assert study.pick_default(d, [], 3) == study.pick_default(d, [], 3)
}

pub fn reply_shape_test() {
  let d = deck.sample()
  let j = study.reply(study.pick(d, [], 1, 2))
  assert string.starts_with(j, "{\"t\":\"study\",\"cards\":[{")
  assert string.contains(j, "\"word\":") && string.contains(j, "\"pos\":") && string.contains(j, "\"ja\":") && string.contains(j, "\"def\":")
  assert study.reply([]) == "{\"t\":\"study\",\"cards\":[]}"
}
