//// ゲートページ → 背景のお願い(Request)と、背景 → ゲートページの答え(Answer)。
//// どちらも JSON 文字列でやりとりする(chrome.runtime.sendMessage の中身)。

import gate_core.{
  type Refusal, type View, BadMinutes, EmptyPurpose, NotIdle, Open, Shut,
  Waiting,
}
import gleam/dynamic/decode
import gleam/json

pub type Request {
  /// いまの様子を教えて
  Get
  /// 目的と分数を答えて入る
  Enter(purpose: String, minutes: Int)
}

pub type Answer {
  Status(view: View, choices: List(Int), domains: List(String))
  Entered
  Refused(Refusal)
  /// 何かが壊れた(読めないお願いなど)
  Failed
}

pub fn encode_request(request: Request) -> String {
  case request {
    Get -> json.object([#("type", json.string("get"))])
    Enter(purpose:, minutes:) ->
      json.object([
        #("type", json.string("enter")),
        #("purpose", json.string(purpose)),
        #("minutes", json.int(minutes)),
      ])
  }
  |> json.to_string
}

pub fn decode_request(raw: String) -> Result(Request, Nil) {
  case json.parse(raw, request_decoder()) {
    Ok(request) -> Ok(request)
    Error(_) -> Error(Nil)
  }
}

fn request_decoder() -> decode.Decoder(Request) {
  use kind <- decode.field("type", decode.string)
  case kind {
    "get" -> decode.success(Get)
    "enter" -> {
      use purpose <- decode.field("purpose", decode.string)
      use minutes <- decode.field("minutes", decode.int)
      decode.success(Enter(purpose:, minutes:))
    }
    _ -> decode.failure(Get, "Request")
  }
}

pub fn encode_answer(answer: Answer) -> String {
  case answer {
    Status(view:, choices:, domains:) -> {
      let #(phase, minutes_left, purpose) = case view {
        Waiting -> #("waiting", 0, "")
        Open(minutes_left:, purpose:) -> #("open", minutes_left, purpose)
        Shut(minutes_left:) -> #("shut", minutes_left, "")
      }
      json.object([
        #("answer", json.string("status")),
        #("phase", json.string(phase)),
        #("minutes_left", json.int(minutes_left)),
        #("purpose", json.string(purpose)),
        #("choices", json.array(choices, json.int)),
        #("domains", json.array(domains, json.string)),
      ])
    }
    Entered -> json.object([#("answer", json.string("entered"))])
    Refused(why) ->
      json.object([
        #("answer", json.string("refused")),
        #("reason", json.string(reason_name(why))),
      ])
    Failed -> json.object([#("answer", json.string("failed"))])
  }
  |> json.to_string
}

/// 読めない答えは Failed として扱う(ゲートページ側は「うまくいかなかった」を出す)
pub fn decode_answer(raw: String) -> Answer {
  case json.parse(raw, answer_decoder()) {
    Ok(answer) -> answer
    Error(_) -> Failed
  }
}

fn answer_decoder() -> decode.Decoder(Answer) {
  use kind <- decode.field("answer", decode.string)
  case kind {
    "status" -> {
      use phase <- decode.field("phase", decode.string)
      use minutes_left <- decode.field("minutes_left", decode.int)
      use purpose <- decode.field("purpose", decode.string)
      use choices <- decode.field("choices", decode.list(decode.int))
      use domains <- decode.field("domains", decode.list(decode.string))
      let view = case phase {
        "open" -> Open(minutes_left:, purpose:)
        "shut" -> Shut(minutes_left:)
        _ -> Waiting
      }
      decode.success(Status(view:, choices:, domains:))
    }
    "entered" -> decode.success(Entered)
    "refused" -> {
      use reason <- decode.field("reason", decode.string)
      decode.success(Refused(reason_from_name(reason)))
    }
    _ -> decode.success(Failed)
  }
}

fn reason_name(why: Refusal) -> String {
  case why {
    NotIdle -> "not_idle"
    BadMinutes -> "bad_minutes"
    EmptyPurpose -> "empty_purpose"
  }
}

fn reason_from_name(name: String) -> Refusal {
  case name {
    "bad_minutes" -> BadMinutes
    "empty_purpose" -> EmptyPurpose
    _ -> NotIdle
  }
}
