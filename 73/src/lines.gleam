//// セリフ(static/defs/lines.json。文面はユーザーが書く)と、そこから1つ選ぶ道具。

import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/list
import gleam/string

/// waiting=待機 / open=許可中にゲートを開いた / shut=締め出し中 /
/// done=許可が切れた直後(お疲れ様でした。ふり返りがあるとき) /
/// review_prompt=ふり返り欄の見出し({purpose} は目的に置き換わる)
pub type Lines {
  Lines(
    waiting: List(String),
    open: List(String),
    shut: List(String),
    done: List(String),
    review_prompt: String,
  )
}

const default_prompt = "目的「{purpose}」は達成できましたか?"

/// 読めない・欄が無いときは、空のセリフ(娘は黙る)と既定の見出し
pub fn decode(raw: String) -> Lines {
  let strings = decode.list(decode.string)
  let decoder = {
    use waiting <- decode.optional_field("waiting", [], strings)
    use open <- decode.optional_field("open", [], strings)
    use shut <- decode.optional_field("shut", [], strings)
    use done <- decode.optional_field("done", [], strings)
    use review_prompt <- decode.optional_field(
      "review_prompt",
      default_prompt,
      decode.string,
    )
    decode.success(Lines(waiting:, open:, shut:, done:, review_prompt:))
  }
  case json.parse(raw, decoder) {
    Ok(lines) -> lines
    Error(_) -> Lines([], [], [], [], default_prompt)
  }
}

/// 候補から1つ。空なら fallback
pub fn pick(items: List(String), fallback: String) -> String {
  case list.drop(items, int.random(list.length(items))) {
    [item, ..] -> item
    [] -> fallback
  }
}

/// {n} を残り分数に
pub fn fill(template: String, minutes: Int) -> String {
  string.replace(template, "{n}", int.to_string(minutes))
}

/// {purpose} を目的に
pub fn fill_purpose(template: String, purpose: String) -> String {
  string.replace(template, "{purpose}", purpose)
}
