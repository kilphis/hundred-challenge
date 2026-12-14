//// ゲートページ(gate.html)の配線。
//// 娘(表情はアクセスごとにランダム)を描き、背景に様子を聞いて、待機なら目的欄、
//// 締め出しなら残り時間を出す。背景とは wire の JSON でやりとりする。

import background
import chrome
import defs
import dom
import gate_core.{
  type Refusal, type View, BadMinutes, EmptyPurpose, NotIdle, Open, Shut,
  Waiting,
}
import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import target
import wire.{Enter, Entered, Get, Refused, Status}

/// セリフ(static/defs/lines.json。文面はユーザーが書く)。{n} は残り分数に置き換わる
type Lines {
  Lines(waiting: List(String), open: List(String), shut: List(String))
}

/// 画面に出している内容。変わらない間は描き直さない(入力中の文字やボタンの選択を消さない)
type Shown {
  Shown(view: View, template: String)
}

/// 背景に様子を聞き直す間隔(ms)。残り分数の表示と、別タブでの変化に追いつくため
const poll_ms = 1500

pub fn main() -> Nil {
  // 拡張の外(開発モード)では、背景の中身もこのページの中で動かす
  case chrome.is_extension() {
    True -> Nil
    False -> background.main()
  }
  let face = pick(defs.faces, "jito")
  dom.render_girl(
    "girl",
    defs.girl_hair,
    defs.girl_outfit,
    face,
    defs.girl_pose,
    4,
  )
  use raw <- chrome.fetch_text("defs/lines.json")
  poll(decode_lines(raw), target.extract(dom.search()), None)
}

fn poll(lines: Lines, to: String, shown: Option(Shown)) -> Nil {
  use raw <- chrome.send_message(wire.encode_request(Get))
  let shown = case wire.decode_answer(raw) {
    Status(view:, choices:, domains:) -> {
      dom.set_text("fatal", "")
      Some(show(lines, to, view, choices, domains, shown))
    }
    _ -> {
      dom.set_text("fatal", "背景と話せません。拡張を再読み込みしてください。")
      shown
    }
  }
  use <- dom.after(poll_ms)
  poll(lines, to, shown)
}

/// 様子が変わったときだけ描き直す。同じ段階(待機/許可/締め出し)の間はセリフを替えない
fn show(
  lines: Lines,
  to: String,
  view: View,
  choices: List(Int),
  domains: List(String),
  prev: Option(Shown),
) -> Shown {
  let template = case prev {
    Some(Shown(view: before, template:)) ->
      case same_phase(before, view) {
        True -> template
        False -> pick(lines_for(lines, view), "")
      }
    None -> pick(lines_for(lines, view), "")
  }
  case prev {
    Some(Shown(view: before, ..)) if before == view -> Nil
    _ -> render(view, template, to, choices, domains)
  }
  Shown(view:, template:)
}

fn render(
  view: View,
  template: String,
  to: String,
  choices: List(Int),
  domains: List(String),
) -> Nil {
  let target = destination(to, domains)
  dom.set_text("line", fill(template, minutes_left(view)))
  dom.set_text("target", "行き先: " <> target)
  dom.set_hidden("form", view != Waiting)
  dom.set_hidden("open", !is_open(view))
  dom.set_hidden("shut", !is_shut(view))
  case view {
    Waiting -> {
      dom.set_title("X ゲート")
      dom.set_text("error", "")
      dom.set_choices("choices", choices_json(choices), fn(_) { sync_enter() })
      dom.on_input("purpose", sync_enter)
      dom.on_submit("form", fn() { submit(target) })
      sync_enter()
    }
    Open(minutes_left:, purpose:) -> {
      dom.set_title("X ゲート — 許可中")
      dom.set_text("open-purpose", "目的: " <> purpose)
      dom.set_text("open-left", "あと " <> int.to_string(minutes_left) <> " 分")
      dom.on_click("back", fn() { dom.go(target) })
    }
    Shut(minutes_left:) -> {
      dom.set_title("X ゲート — 締め出し中")
      dom.set_text("shut-left", "あと " <> int.to_string(minutes_left) <> " 分")
    }
  }
}

/// 目的が書かれて、分数が選ばれているときだけ「入る」を押せる
fn sync_enter() -> Nil {
  let ready =
    string.trim(dom.get_value("purpose")) != ""
    && dom.picked_minutes("choices") > 0
  dom.set_disabled("enter", !ready)
}

fn submit(target: String) -> Nil {
  let purpose = dom.get_value("purpose")
  let minutes = dom.picked_minutes("choices")
  dom.set_disabled("enter", True)
  use raw <- chrome.send_message(wire.encode_request(Enter(purpose:, minutes:)))
  case wire.decode_answer(raw) {
    // 背景が許可の規則を外し終えてから答えているので、すぐ行ってよい
    Entered -> dom.go(target)
    Refused(why) -> {
      dom.set_text("error", refusal_text(why))
      sync_enter()
    }
    _ -> {
      dom.set_text("error", "うまくいきませんでした。もう一度。")
      sync_enter()
    }
  }
}

fn refusal_text(why: Refusal) -> String {
  case why {
    EmptyPurpose -> "目的を書いてください。"
    BadMinutes -> "分数を選んでください。"
    NotIdle -> "いまは入れません。"
  }
}

/// 元の行き先。検査を通らない・無いときは、対象ドメインの先頭のトップページ
fn destination(to: String, domains: List(String)) -> String {
  case target.safe(to, string.join(domains, ",")) {
    "" ->
      case domains {
        [first, ..] -> "https://" <> first <> "/"
        [] -> "https://x.com/"
      }
    safe -> safe
  }
}

// ---- 小さな道具 ----

fn same_phase(a: View, b: View) -> Bool {
  case a, b {
    Waiting, Waiting -> True
    Open(..), Open(..) -> True
    Shut(..), Shut(..) -> True
    _, _ -> False
  }
}

fn is_open(view: View) -> Bool {
  case view {
    Open(..) -> True
    _ -> False
  }
}

fn is_shut(view: View) -> Bool {
  case view {
    Shut(..) -> True
    _ -> False
  }
}

fn minutes_left(view: View) -> Int {
  case view {
    Waiting -> 0
    Open(minutes_left:, ..) -> minutes_left
    Shut(minutes_left:) -> minutes_left
  }
}

fn lines_for(lines: Lines, view: View) -> List(String) {
  case view {
    Waiting -> lines.waiting
    Open(..) -> lines.open
    Shut(..) -> lines.shut
  }
}

fn fill(template: String, minutes: Int) -> String {
  string.replace(template, "{n}", int.to_string(minutes))
}

fn pick(items: List(String), fallback: String) -> String {
  case list.drop(items, int.random(list.length(items))) {
    [item, ..] -> item
    [] -> fallback
  }
}

fn choices_json(choices: List(Int)) -> String {
  json.array(choices, json.int) |> json.to_string
}

fn decode_lines(raw: String) -> Lines {
  let strings = decode.list(decode.string)
  let decoder = {
    use waiting <- decode.optional_field("waiting", [], strings)
    use open <- decode.optional_field("open", [], strings)
    use shut <- decode.optional_field("shut", [], strings)
    decode.success(Lines(waiting:, open:, shut:))
  }
  case json.parse(raw, decoder) {
    Ok(lines) -> lines
    Error(_) -> Lines([], [], [])
  }
}
