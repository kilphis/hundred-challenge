//// ゲートページ(gate.html)の配線。
//// 娘(表情はアクセスごとにランダム)を描き、背景に様子を聞いて、待機なら目的欄、
//// 締め出しなら残り時間と(あれば)ふり返り欄を出す。背景とは wire の JSON でやりとりする。

import background
import chrome
import defs
import dom
import gate_core.{
  type Refusal, type View, BadMinutes, EmptyPurpose, NotIdle, Open, Shut,
  Waiting,
}
import gleam/int
import gleam/json
import gleam/option.{type Option, None, Some}
import gleam/string
import lines.{type Lines}
import store.{type Entry}
import target
import wire.{Enter, Entered, Get, Reflect, Refused, Saved, Status}

/// 画面に出している内容。変わらない間は描き直さない(入力中の文字やボタンの選択を消さない)
/// review_at = いま見せているふり返りの対象(ログの at)
type Shown {
  Shown(view: View, template: String, review_at: Option(Int))
}

/// 背景に様子を聞き直す間隔(ms)。残り分数の表示と、別タブでの変化に追いつくため
const poll_ms = 1500

/// 入力が止まってからふり返りを保存するまで(ms)
const save_after_ms = 700

pub fn main() -> Nil {
  // 拡張の外(開発モード)では、背景の中身もこのページの中で動かす
  case chrome.is_extension() {
    True -> Nil
    False -> background.main()
  }
  let face = lines.pick(defs.faces, "jito")
  dom.render_girl(
    "girl",
    defs.girl_hair,
    defs.girl_outfit,
    face,
    defs.girl_pose,
    4,
  )
  use raw <- chrome.fetch_text("defs/lines.json")
  poll(lines.decode(raw), face, target.extract(dom.search()), None)
}

fn poll(ls: Lines, face: String, to: String, shown: Option(Shown)) -> Nil {
  use raw <- chrome.send_message(wire.encode_request(Get))
  let shown = case wire.decode_answer(raw) {
    Status(view:, choices:, domains:, review:) -> {
      dom.set_text("fatal", "")
      Some(show(ls, face, to, view, choices, domains, review, shown))
    }
    _ -> {
      dom.set_text("fatal", "背景と話せません。拡張を再読み込みしてください。")
      shown
    }
  }
  use <- dom.after(poll_ms)
  poll(ls, face, to, shown)
}

/// 様子が変わったときだけ描き直す。同じ段階(待機/許可/締め出し)の間はセリフを替えない。
/// ふり返り欄は、対象の回が変わったときだけ作り直す(入力中の文字を守る)
fn show(
  ls: Lines,
  face: String,
  to: String,
  view: View,
  choices: List(Int),
  domains: List(String),
  review: Option(Entry),
  prev: Option(Shown),
) -> Shown {
  let prev_at = case prev {
    Some(Shown(review_at:, ..)) -> review_at
    None -> None
  }
  let review = visible_review(view, review, prev_at)
  let template = case prev {
    Some(Shown(view: before, template:, ..)) ->
      case same_phase(before, view) {
        True -> template
        False -> pick_line(ls, face, view, review)
      }
    None -> pick_line(ls, face, view, review)
  }
  case prev {
    Some(Shown(view: before, ..)) if before == view -> Nil
    _ -> render(view, template, to, choices, domains)
  }
  let review_at = option.map(review, fn(entry) { entry.at })
  case review_at == prev_at {
    True -> Nil
    False -> render_review(ls, review)
  }
  Shown(view:, template:, review_at:)
}

/// ふり返り欄を出す場面: 締め出し中(許可が切れた直後から)と、
/// 待機でまだ書いていないとき。書き始めたら、同じ回の間は出し続ける
fn visible_review(
  view: View,
  review: Option(Entry),
  prev_at: Option(Int),
) -> Option(Entry) {
  case view, review {
    Shut(..), Some(entry) -> Some(entry)
    Waiting, Some(entry) ->
      case entry.reflection == "" || prev_at == Some(entry.at) {
        True -> Some(entry)
        False -> None
      }
    _, _ -> None
  }
}

fn pick_line(
  ls: Lines,
  face: String,
  view: View,
  review: Option(Entry),
) -> String {
  let kind = case view, review {
    Waiting, _ -> lines.Waiting
    Open(..), _ -> lines.Open
    // 許可が切れた直後は「お疲れ様でした」。ふり返りの対象があるときだけ
    Shut(..), Some(_) -> lines.Done
    Shut(..), None -> lines.Shut
  }
  lines.pick(lines.candidates(ls, kind, face, chrome.hour_of_day()), "")
}

fn render(
  view: View,
  template: String,
  to: String,
  choices: List(Int),
  domains: List(String),
) -> Nil {
  let target = destination(to, domains)
  dom.set_text("line", lines.fill(template, minutes_left(view)))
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

fn render_review(ls: Lines, review: Option(Entry)) -> Nil {
  case review {
    None -> dom.set_hidden("review", True)
    Some(entry) -> {
      dom.set_hidden("review", False)
      dom.set_text(
        "review-title",
        lines.fill_purpose(ls.review_prompt, entry.purpose),
      )
      dom.set_value("reflection", entry.reflection)
      dom.set_text("review-status", "")
      // 打つのが止まったら保存。欄を離れたときにもすぐ保存
      dom.on_input("reflection", fn() {
        dom.set_text("review-status", "…")
        dom.debounce("reflection", save_after_ms, fn() { save(entry.at) })
      })
      dom.on_blur("reflection", fn() { save(entry.at) })
    }
  }
}

fn save(at: Int) -> Nil {
  let text = dom.get_value("reflection")
  use raw <- chrome.send_message(wire.encode_request(Reflect(at:, text:)))
  case wire.decode_answer(raw) {
    Saved -> dom.set_text("review-status", "保存しました " <> dom.clock())
    _ -> dom.set_text("review-status", "保存できませんでした")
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

fn choices_json(choices: List(Int)) -> String {
  json.array(choices, json.int) |> json.to_string
}
