//// セリフ(static/defs/lines.json。文面はユーザーが書く)と、そこから1つ選ぶ道具。

import gleam/dict.{type Dict}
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
    by_face: Dict(String, Pools),
    night: List(String),
    review_prompt: String,
  )
}

/// 表情ごとの追加セリフ(共通の候補に足される)
pub type Pools {
  Pools(
    waiting: List(String),
    open: List(String),
    shut: List(String),
    done: List(String),
  )
}

/// 場面
pub type Kind {
  Waiting
  Open
  Shut
  Done
}

/// 深夜とみなす時刻(この時から、この時の手前まで)。待機のセリフに night が足される
pub const night_from = 0

pub const night_to = 5

const default_prompt = "目的「{purpose}」は達成できましたか?"

/// 読めない・欄が無いときは、空のセリフ(娘は黙る)と既定の見出し
pub fn decode(raw: String) -> Lines {
  let strings = decode.list(decode.string)
  let decoder = {
    use waiting <- decode.optional_field("waiting", [], strings)
    use open <- decode.optional_field("open", [], strings)
    use shut <- decode.optional_field("shut", [], strings)
    use done <- decode.optional_field("done", [], strings)
    use by_face <- decode.optional_field(
      "by_face",
      dict.new(),
      decode.dict(decode.string, pools_decoder()),
    )
    use night <- decode.optional_field("night", [], strings)
    use review_prompt <- decode.optional_field(
      "review_prompt",
      default_prompt,
      decode.string,
    )
    decode.success(Lines(
      waiting:,
      open:,
      shut:,
      done:,
      by_face:,
      night:,
      review_prompt:,
    ))
  }
  case json.parse(raw, decoder) {
    Ok(lines) -> lines
    Error(_) -> Lines([], [], [], [], dict.new(), [], default_prompt)
  }
}

fn pools_decoder() -> decode.Decoder(Pools) {
  let strings = decode.list(decode.string)
  use waiting <- decode.optional_field("waiting", [], strings)
  use open <- decode.optional_field("open", [], strings)
  use shut <- decode.optional_field("shut", [], strings)
  use done <- decode.optional_field("done", [], strings)
  decode.success(Pools(waiting:, open:, shut:, done:))
}

/// 場面・表情・時刻に合う候補を全部集める(共通 + その表情の分 + 深夜の待機)
pub fn candidates(ls: Lines, kind: Kind, face: String, hour: Int) -> List(String) {
  let extra = case dict.get(ls.by_face, face) {
    Ok(p) ->
      case kind {
        Waiting -> p.waiting
        Open -> p.open
        Shut -> p.shut
        Done -> p.done
      }
    Error(_) -> []
  }
  let base = case kind {
    Waiting -> ls.waiting
    Open -> ls.open
    Shut -> ls.shut
    Done -> ls.done
  }
  let late = case kind, hour >= night_from && hour < night_to {
    Waiting, True -> ls.night
    _, _ -> []
  }
  list.flatten([base, extra, late])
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
