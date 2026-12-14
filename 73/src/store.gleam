//// storage.local に置くものの JSON 変換。壊れた・空の値は安全側(待機 / 既定値)に倒す。

import defs
import gate_core.{type State, Allowed, Idle, Locked}
import gleam/dynamic/decode
import gleam/json

pub fn encode_state(state: State) -> String {
  case state {
    Idle -> json.object([#("kind", json.string("idle"))])
    Allowed(until:, purpose:) ->
      json.object([
        #("kind", json.string("allowed")),
        #("until", json.int(until)),
        #("purpose", json.string(purpose)),
      ])
    Locked(until:) ->
      json.object([
        #("kind", json.string("locked")),
        #("until", json.int(until)),
      ])
  }
  |> json.to_string
}

/// 空・壊れた JSON・知らない kind はすべて待機にする(締め出しが外れる方向だが、
/// storage が壊れるのは拡張の外から触ったときだけ)
pub fn decode_state(raw: String) -> State {
  case json.parse(raw, state_decoder()) {
    Ok(state) -> state
    Error(_) -> Idle
  }
}

fn state_decoder() -> decode.Decoder(State) {
  use kind <- decode.field("kind", decode.string)
  case kind {
    "allowed" -> {
      use until <- decode.field("until", decode.int)
      use purpose <- decode.field("purpose", decode.string)
      decode.success(Allowed(until:, purpose:))
    }
    "locked" -> {
      use until <- decode.field("until", decode.int)
      decode.success(Locked(until:))
    }
    "idle" -> decode.success(Idle)
    _ -> decode.failure(Idle, "State")
  }
}

/// 開発用の差し替え(storage の "dev")。無ければ defs の値
pub type Dev {
  Dev(minute_ms: Int, domains: List(String))
}

pub fn decode_dev(raw: String) -> Dev {
  let fallback = Dev(defs.minute_ms, defs.domains)
  case json.parse(raw, dev_decoder()) {
    Ok(Dev(minute_ms:, domains:)) if minute_ms > 0 && domains != [] ->
      Dev(minute_ms:, domains:)
    _ -> fallback
  }
}

fn dev_decoder() -> decode.Decoder(Dev) {
  use minute_ms <- decode.optional_field(
    "minute_ms",
    defs.minute_ms,
    decode.int,
  )
  use domains <- decode.optional_field(
    "domains",
    defs.domains,
    decode.list(decode.string),
  )
  decode.success(Dev(minute_ms:, domains:))
}

/// 「いつ・何のために・何分」の1件(ログへの追記用)
pub fn encode_log_entry(at: Int, purpose: String, minutes: Int) -> String {
  json.object([
    #("at", json.int(at)),
    #("purpose", json.string(purpose)),
    #("minutes", json.int(minutes)),
  ])
  |> json.to_string
}
