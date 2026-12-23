//// 単語帳(単語クイズの材料)。data/decks.json の登録簿から起動時に読み、persistent_term に置く。
//// 組み込みの練習帳(自作の語だけ)を必ず末尾に足す。data/ が無い環境・テストはこれだけで遊べる。
//// 帳の JSON は data/ の中だけに置く(授業資料由来で著作物。web/ や commit には載せない)。

import defs
import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/io
import gleam/json
import gleam/list
import gleam/result
import gleam/string
import simplifile

pub type Word {
  Word(
    id: String,
    word: String,
    pos: String,
    pos_group: String,
    ipa: String,
    def_en: String,
    ja: String,
    ja_list: List(String),
  )
}

pub type Deck {
  Deck(id: String, title: String, words: List(Word))
}

// ---- 読み込み ----

fn word_decoder() -> decode.Decoder(Word) {
  use id <- decode.field("id", decode.string)
  use word <- decode.field("word", decode.string)
  use ja <- decode.field("ja", decode.string)
  use pos <- decode.optional_field("pos", "", decode.string)
  use group <- decode.optional_field("pos_group", "", decode.string)
  use ipa <- decode.optional_field("ipa", "", decode.string)
  use def_en <- decode.optional_field("def_en", "", decode.string)
  use ja_list <- decode.optional_field("ja_list", [], decode.list(decode.string))
  decode.success(Word(
    id: id,
    word: word,
    pos: pos,
    pos_group: case group {
      "" -> group_of(pos)
      g -> g
    },
    ipa: ipa,
    def_en: def_en,
    ja: ja,
    ja_list: case ja_list {
      [] -> split_ja(ja)
      l -> l
    },
  ))
}

/// 品詞の表記("adj." "v.phr." など)から判定用のグループを決める。兼用("n./v.")は先頭
pub fn group_of(pos: String) -> String {
  let p = string.lowercase(pos)
  case
    string.starts_with(p, "adj"),
    string.starts_with(p, "adv"),
    string.starts_with(p, "prep"),
    string.starts_with(p, "n"),
    string.starts_with(p, "v")
  {
    True, _, _, _, _ -> "adj"
    _, True, _, _, _ -> "adv"
    _, _, True, _, _ -> "prep"
    _, _, _, True, _ -> "noun"
    _, _, _, _, True -> "verb"
    _, _, _, _, _ -> "phrase"
  }
}

/// 「、」で分ける。全角かっこの中は分けない
pub fn split_ja(ja: String) -> List(String) {
  let #(parts, cur, _) =
    string.to_graphemes(ja)
    |> list.fold(#([], "", 0), fn(acc, g) {
      let #(parts, cur, depth) = acc
      case g {
        "（" -> #(parts, cur <> g, depth + 1)
        "）" -> #(parts, cur <> g, depth - 1)
        "、" if depth <= 0 -> #([cur, ..parts], "", depth)
        _ -> #(parts, cur <> g, depth)
      }
    })
  [cur, ..parts]
  |> list.reverse
  |> list.map(string.trim)
  |> list.filter(fn(p) { p != "" })
}

fn check(w: Word) -> Result(Word, String) {
  case string.trim(w.id) == "" || string.trim(w.word) == "" || string.trim(w.ja) == "" {
    True -> Error("必須欄(id word ja)が空の語がある: " <> w.id)
    False -> Ok(w)
  }
}

/// 帳の JSON(語の配列)を読む。必須欄の欠け・語数不足は Error
pub fn parse(id: String, title: String, text: String) -> Result(Deck, String) {
  use words <- result.try(
    json.parse(text, decode.list(word_decoder()))
    |> result.map_error(fn(_) { "JSON が読めない(語の配列で id word ja が要る)" }),
  )
  use words <- result.try(list.try_map(words, check))
  case list.length(words) < defs.wq_min_words {
    True -> Error("語が少ない(" <> string.inspect(list.length(words)) <> "語。" <> string.inspect(defs.wq_min_words) <> "語以上が要る)")
    False -> Ok(Deck(id, title, words))
  }
}

type Entry {
  Entry(id: String, title: String, file: String)
}

fn entry_decoder() -> decode.Decoder(Entry) {
  use id <- decode.field("id", decode.string)
  use title <- decode.field("title", decode.string)
  use file <- decode.field("file", decode.string)
  decode.success(Entry(id, title, file))
}

fn load_entry(dir: String, e: Entry) -> Result(Deck, Nil) {
  let res = case simplifile.read(dir <> "/" <> e.file) {
    Error(_) -> Error("ファイルが読めない")
    Ok(text) -> parse(e.id, e.title, text)
  }
  case res {
    Ok(d) -> Ok(d)
    Error(why) -> {
      io.println("単語帳 " <> e.id <> "(" <> e.file <> ") を飛ばした: " <> why)
      Error(Nil)
    }
  }
}

/// dir/decks.json の登録簿から帳を読み、組み込みの練習帳を足して保存する。読めない帳は名前つきでログに出して飛ばす
pub fn load_dir(dir: String) -> List(Deck) {
  let loaded = case simplifile.read(dir <> "/decks.json") {
    Error(_) -> []
    Ok(text) ->
      case json.parse(text, decode.list(entry_decoder())) {
        Ok(entries) -> list.filter_map(entries, fn(e) { load_entry(dir, e) })
        Error(_) -> {
          io.println("単語帳の登録簿 " <> dir <> "/decks.json が読めないので飛ばした")
          []
        }
      }
  }
  let decks = list.append(loaded, [sample()])
  install(decks)
  decks
}

// ---- 保存と引き ----

@external(erlang, "persistent_term", "put")
fn pt_put(key: String, value: List(Deck)) -> Dynamic

@external(erlang, "persistent_term", "get")
fn pt_get(key: String, default: List(Deck)) -> List(Deck)

pub fn install(decks: List(Deck)) -> Nil {
  let _ = pt_put("wordquiz_decks", decks)
  Nil
}

/// 登録済みの帳(未登録なら組み込みだけ)
pub fn all() -> List(Deck) {
  pt_get("wordquiz_decks", [sample()])
}

/// id で引く。無ければ先頭の帳
pub fn find(id: String) -> Deck {
  let decks = all()
  case list.find(decks, fn(d) { d.id == id }) {
    Ok(d) -> d
    Error(_) ->
      case decks {
        [d, ..] -> d
        [] -> sample()
      }
  }
}

pub fn has(id: String) -> Bool {
  list.any(all(), fn(d) { d.id == id })
}

// ---- 組み込みの練習帳(自作) ----

fn w(id: String, pos: String, ipa: String, def_en: String, ja: String) -> Word {
  Word(
    id: id,
    word: id,
    pos: pos,
    pos_group: group_of(pos),
    ipa: ipa,
    def_en: def_en,
    ja: ja,
    ja_list: split_ja(ja),
  )
}

pub const sample_id = "sample"

pub fn sample() -> Deck {
  Deck(sample_id, "練習帳(12語)", [
    w("library", "n.", "ˈlaɪbrəri", "a building with many books that people can read", "図書館"),
    w("bridge", "n.", "brɪdʒ", "a structure that lets you cross a river", "橋"),
    w("teacher", "n.", "ˈtiːtʃər", "a person whose job is to help students learn", "先生"),
    w("garden", "n.", "ˈɡɑːrdn", "a piece of land where flowers or vegetables grow", "庭"),
    w("window", "n.", "ˈwɪndoʊ", "an opening in a wall that lets in light", "窓"),
    w("season", "n.", "ˈsiːzn", "one of the four parts of the year, such as spring", "季節"),
    w("borrow", "v.", "ˈbɑːroʊ", "to take something and give it back later", "借りる"),
    w("arrive", "v.", "əˈraɪv", "to reach the place you were going to", "到着する"),
    w("forget", "v.", "fərˈɡet", "to fail to remember something", "忘れる"),
    w("carry", "v.", "ˈkæri", "to hold something and take it to another place", "運ぶ"),
    w("quiet", "adj.", "ˈkwaɪət", "making very little noise", "静かな"),
    w("heavy", "adj.", "ˈhevi", "weighing a lot and hard to lift", "重い"),
  ])
}
