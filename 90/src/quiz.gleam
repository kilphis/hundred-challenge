//// 単語クイズの出題(純関数・seed つき)。問題の種 = 語 × 形式。袋(bag)を大会ごとに混ぜ、試合ごとに窓をずらして読む。
//// 誤答は「紛らわしい・ヒントになる語」を除き、同じ品詞を優先して3つ選ぶ。

import deck.{type Deck, type Word}
import defs
import gleam/list
import gleam/string
import rng

pub type Form {
  En2Ja
  Ja2En
  Def2En
}

pub type Question {
  Question(
    word: Word,
    form: Form,
    prompt: String,
    hint: String,
    choices: List(String),
    /// 正解の番号(サーバー内だけ。公開前は外へ出さない)
    answer: Int,
  )
}

pub type Pair =
  #(Word, Form)

pub fn form_name(f: Form) -> String {
  case f {
    En2Ja -> "en2ja"
    Ja2En -> "ja2en"
    Def2En -> "def2en"
  }
}

pub fn form_of(s: String) -> Result(Form, Nil) {
  case s {
    "en2ja" -> Ok(En2Ja)
    "ja2en" -> Ok(Ja2En)
    "def2en" -> Ok(Def2En)
    _ -> Error(Nil)
  }
}

/// 出題の種(語 × 形式)。定義が空の語は定義の形式から外す
pub fn pairs(d: Deck, forms: List(Form)) -> List(Pair) {
  list.flat_map(d.words, fn(wd) {
    list.filter_map(forms, fn(f) {
      case f, wd.def_en {
        Def2En, "" -> Error(Nil)
        _, _ -> Ok(#(wd, f))
      }
    })
  })
}

/// 形式ごとの制限時間(ms)
pub fn move_ms(f: Form) -> Int {
  case f {
    Def2En -> defs.wq_move_def_ms
    _ -> defs.wq_move_ms
  }
}

/// 形式ごとのボットの回答時間の幅(ms)
pub fn bot_range(f: Form) -> #(Int, Int) {
  case f {
    Def2En -> #(defs.wq_bot_def_min_ms, defs.wq_bot_def_max_ms)
    _ -> #(defs.wq_bot_min_ms, defs.wq_bot_max_ms)
  }
}

/// ロビーで選んだ出題形式(key)の形式の一覧。mix・未知の値は混ぜる。
/// 選んだ形式の問題がその帳で wq_min_words 本に満たない(定義が無い語ばかり等)ときも混ぜる
pub fn forms_for(d: Deck, key: String) -> List(Form) {
  case form_of(key) {
    Ok(f) ->
      case usable(d, f) {
        True -> [f]
        False -> default_forms()
      }
    Error(_) -> default_forms()
  }
}

/// その帳で、この形式だけで遊べるか
pub fn usable(d: Deck, f: Form) -> Bool {
  list.length(pairs(d, [f])) >= defs.wq_min_words
}

pub fn default_forms() -> List(Form) {
  list.filter_map(defs.wq_forms, form_of)
}

/// 大会ごとの袋(全問を tseed で混ぜたもの)
pub fn bag(d: Deck, forms: List(Form), tseed: Int) -> List(Pair) {
  rng.shuffle(pairs(d, forms), tseed).0
}

/// 試合 slot の窓: 袋を per × slot 番目から回して読む(長さは袋と同じ。尽きたら先頭に戻る)
pub fn window(b: List(Pair), slot: Int, per: Int) -> List(Pair) {
  case list.length(b) {
    0 -> []
    n -> {
      let k = { slot * per } % n
      list.append(list.drop(b, k), list.take(b, k))
    }
  }
}

/// 次の問題の種。既出の語は飛ばす(語が尽きたら既出を忘れて先頭から)。
/// 戻り値: 種・残りの窓・既出の語 id
pub fn next(
  rest: List(Pair),
  all: List(Pair),
  used: List(String),
) -> Result(#(Pair, List(Pair), List(String)), Nil) {
  let rest = case rest {
    [] -> all
    r -> r
  }
  case drop_used(rest, used) {
    Ok(#(p, after)) -> Ok(#(p, after, [p.0.id, ..used]))
    Error(_) ->
      case all {
        [p, ..after] -> Ok(#(p, after, [p.0.id]))
        [] -> Error(Nil)
      }
  }
}

fn drop_used(rest: List(Pair), used: List(String)) -> Result(#(Pair, List(Pair)), Nil) {
  case rest {
    [] -> Error(Nil)
    [p, ..after] ->
      case list.contains(used, p.0.id) {
        True -> drop_used(after, used)
        False -> Ok(#(p, after))
      }
  }
}

// ---- 誤答 ----

fn label(wd: Word, f: Form) -> String {
  case f {
    En2Ja -> wd.ja
    _ -> wd.word
  }
}

fn lower(s: String) -> String {
  string.lowercase(s)
}

/// ① 見出しが同じ(兼用の語)
fn same_head(a: Word, b: Word) -> Bool {
  lower(a.word) == lower(b.word)
}

/// ② 日本語の訳が互いの部分文字列(証明/証明する)
fn ja_overlap(a: Word, b: Word) -> Bool {
  list.any(a.ja_list, fn(x) {
    list.any(b.ja_list, fn(y) { string.contains(x, y) || string.contains(y, x) })
  })
}

/// ③ 片方の語(4字以上)が他方の定義文に出てくる
fn in_def(a: Word, b: Word) -> Bool {
  mentions(a.def_en, b.word) || mentions(b.def_en, a.word)
}

fn mentions(def: String, word: String) -> Bool {
  let w = lower(word)
  string.length(w) >= 4 && string.contains(lower(def), w)
}

/// 緩め方 level: 0=全部除く 1=①を許す 2=①②を許す 3=①②③を許す
fn allowed(level: Int, ans: Word, c: Word) -> Bool {
  { level >= 1 || !same_head(ans, c) }
  && { level >= 2 || !ja_overlap(ans, c) }
  && { level >= 3 || !in_def(ans, c) }
}

/// 答えの語以外から3つ。同じ品詞を優先し、足りなければ他の品詞・除外の緩和で埋める。
/// 選択肢の表記は互いに重複しない(これは緩めない)
pub fn distractors(d: Deck, ans: Word, f: Form, seed: Int) -> #(List(Word), Int) {
  let #(cands, seed2) = rng.shuffle(list.filter(d.words, fn(c) { c.id != ans.id }), seed)
  let #(same, other) = list.partition(cands, fn(c) { c.pos_group == ans.pos_group })
  let ordered = list.append(same, other)
  #(pick(ordered, ans, f, 0), seed2)
}

fn pick(ordered: List(Word), ans: Word, f: Form, level: Int) -> List(Word) {
  let need = defs.wq_choices - 1
  let got =
    list.fold(ordered, [], fn(acc, c) {
      let taken = [label(ans, f), ..list.map(acc, fn(x) { label(x, f) })]
      case
        list.length(acc) < need
        && allowed(level, ans, c)
        && !list.contains(taken, label(c, f))
      {
        True -> [c, ..acc]
        False -> acc
      }
    })
  case list.length(got) >= need || level >= 3 {
    True -> list.reverse(got)
    False -> pick(ordered, ans, f, level + 1)
  }
}

// ---- 1問を作る ----

/// 定義の中の答えの語を伏せる(大文字小文字の違いも)
pub fn blank(def: String, word: String) -> String {
  let lw = lower(word)
  let cap = string.uppercase(string.slice(lw, 0, 1)) <> string.drop_start(lw, 1)
  def
  |> string.replace(lw, defs.wq_blank)
  |> string.replace(cap, defs.wq_blank)
  |> string.replace(string.uppercase(lw), defs.wq_blank)
}

fn pos_hint(wd: Word) -> String {
  case wd.pos {
    "" -> ""
    p -> "(" <> p <> ")"
  }
}

fn hint_of(wd: Word, f: Form) -> String {
  case f, wd.ipa {
    En2Ja, "" -> pos_hint(wd)
    En2Ja, ipa -> pos_hint(wd) <> " " <> ipa
    _, _ -> pos_hint(wd)
  }
}

/// 1問を作る。戻り値は問題と次の seed
pub fn make(d: Deck, p: Pair, seed: Int) -> #(Question, Int) {
  let #(wd, f) = p
  let #(ds, s2) = distractors(d, wd, f, seed)
  let #(shuffled, s3) = rng.shuffle([wd, ..ds], s2)
  let answer = case list.index_map(shuffled, fn(x, i) { #(x.id, i) }) |> list.find(fn(t) { t.0 == wd.id }) {
    Ok(#(_, i)) -> i
    Error(_) -> 0
  }
  let prompt = case f {
    En2Ja -> wd.word
    Ja2En -> wd.ja
    Def2En -> blank(wd.def_en, wd.word)
  }
  let choice_form = case f {
    En2Ja -> En2Ja
    _ -> Ja2En
  }
  #(
    Question(
      word: wd,
      form: f,
      prompt: prompt,
      hint: hint_of(wd, f),
      choices: list.map(shuffled, fn(x) { label(x, choice_form) }),
      answer: answer,
    ),
    s3,
  )
}
