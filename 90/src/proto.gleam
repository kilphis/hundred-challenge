//// 画面から来るメッセージの読み取り(形は PROTOCOL.md)

import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/json
import gleam/option.{type Option, None}

pub type Msg {
  Hi(token: Option(String), name: Option(String), role: Option(String))
  SetRole(role: String)
  Hb(vis: String, online: Bool)
  Diag(code: Int, hidden: Bool, online: Bool, ms: Int)
  In(match: String, data: Dynamic)
  Host(op: String, match: String, action: String, pid: String, conn: Int, key: String)
  Claim(pid: String)
  Follow
  Study
}

fn decoder() -> decode.Decoder(Msg) {
  use t <- decode.field("t", decode.string)
  case t {
    "hi" -> {
      use token <- decode.optional_field("token", None, decode.optional(decode.string))
      use name <- decode.optional_field("name", None, decode.optional(decode.string))
      use role <- decode.optional_field("role", None, decode.optional(decode.string))
      decode.success(Hi(token, name, role))
    }
    "hb" -> {
      use vis <- decode.optional_field("vis", "", decode.string)
      use on <- decode.optional_field("on", True, decode.bool)
      decode.success(Hb(vis, on))
    }
    "diag" -> {
      use code <- decode.optional_field("code", -1, decode.int)
      use hidden <- decode.optional_field("hidden", False, decode.bool)
      use on <- decode.optional_field("on", True, decode.bool)
      use ms <- decode.optional_field("ms", 0, decode.int)
      decode.success(Diag(code, hidden, on, ms))
    }
    "in" -> {
      use m <- decode.field("match", decode.string)
      use data <- decode.field("data", decode.dynamic)
      decode.success(In(m, data))
    }
    "host" -> {
      use op <- decode.field("op", decode.string)
      use m <- decode.optional_field("match", "", decode.string)
      use action <- decode.optional_field("action", "", decode.string)
      use pid <- decode.optional_field("pid", "", decode.string)
      use conn <- decode.optional_field("conn", -1, decode.int)
      use key <- decode.optional_field("key", "", decode.string)
      decode.success(Host(op, m, action, pid, conn, key))
    }
    "claim" -> {
      use pid <- decode.field("pid", decode.string)
      decode.success(Claim(pid))
    }
    "setrole" -> {
      use role <- decode.field("role", decode.string)
      decode.success(SetRole(role))
    }
    "follow" -> decode.success(Follow)
    "study" -> decode.success(Study)
    _ -> decode.failure(Follow, "t")
  }
}

pub fn parse(text: String) -> Result(Msg, Nil) {
  case json.parse(text, decoder()) {
    Ok(m) -> Ok(m)
    Error(_) -> Error(Nil)
  }
}
