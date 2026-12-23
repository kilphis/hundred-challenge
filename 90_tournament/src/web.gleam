//// HTTP と WebSocket の入口(mist)。道と返り値は PROTOCOL.md。
//// ホスト判定は昨日と同じ: このPCのループバックから、転送ヘッダーなしで来たときだけホスト。

import gleam/bit_array
import gleam/bytes_tree
import gleam/dynamic/decode
import gleam/erlang/process.{type Subject}
import gleam/http.{Get, Options, Post}
import gleam/http/request.{type Request}
import gleam/http/response.{type Response}
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import mist.{type Connection, type ResponseData}
import registry
import room_actor
import simplifile
import util

pub type Config {
  Config(
    registry: Subject(registry.Msg),
    web_dir: String,
    public_url: Option(String),
    lan_url: Option(String),
    develop: Bool,
  )
}

type WsState {
  WsState(id: Int, room: Subject(room_actor.Msg))
}

pub fn handler(cfg: Config) -> fn(Request(Connection)) -> Response(ResponseData) {
  fn(req) {
    let resp = route(cfg, req)
    case cfg.develop && list.first(request.path_segments(req)) == Ok("api") {
      True ->
        resp
        |> response.set_header("access-control-allow-origin", "*")
        |> response.set_header("access-control-allow-headers", "content-type")
        |> response.set_header("access-control-allow-methods", "GET, POST, OPTIONS")
      False -> resp
    }
  }
}

fn route(cfg: Config, req: Request(Connection)) -> Response(ResponseData) {
  case request.path_segments(req), req.method {
    ["api", ..], Options -> text(204, "text/plain", "")
    ["api", "info"], Get -> info(cfg, req)
    ["api", "rooms"], Post -> create(cfg, req)
    ["api", "rooms", code], Get -> room_exists(cfg, code)
    ["ws"], _ -> ws(cfg, req, query(req, "code"))
    ["ws", code], _ -> ws(cfg, req, code)
    segs, Get -> static(cfg, segs)
    _, _ -> text(405, "text/plain", "method not allowed")
  }
}

// ---- 応答の道具 ----

fn text(status: Int, ctype: String, body: String) -> Response(ResponseData) {
  response.new(status)
  |> response.set_header("content-type", ctype)
  |> response.set_header("cache-control", "no-store")
  |> response.set_body(mist.Bytes(bytes_tree.from_string(body)))
}

fn json_resp(status: Int, j: json.Json) -> Response(ResponseData) {
  text(status, "application/json; charset=utf-8", json.to_string(j))
}

fn query(req: Request(Connection), key: String) -> String {
  request.get_query(req)
  |> result.unwrap([])
  |> list.key_find(key)
  |> result.unwrap("")
}

/// このPCのブラウザか(ループバックかつ転送ヘッダー無し。トンネル・LAN 経由は false)
fn is_host(req: Request(Connection)) -> Bool {
  let loopback = case mist.get_connection_info(req.body) {
    Ok(mist.ConnectionInfo(_, mist.IpV4(127, _, _, _))) -> True
    Ok(mist.ConnectionInfo(_, mist.IpV6(0, 0, 0, 0, 0, 0, 0, 1))) -> True
    _ -> False
  }
  let forwarded =
    list.any(
      ["cf-connecting-ip", "x-forwarded-for", "x-real-ip", "forwarded", "cf-ray", "cf-visitor"],
      fn(h) { result.is_ok(request.get_header(req, h)) },
    )
  loopback && !forwarded
}

// ---- API ----

fn info(cfg: Config, req: Request(Connection)) -> Response(ResponseData) {
  json_resp(
    200,
    json.object([
      #("isHost", json.bool(is_host(req))),
      #("publicUrl", json.nullable(cfg.public_url, json.string)),
      #("lanUrl", json.nullable(cfg.lan_url, json.string)),
      #("develop", json.bool(cfg.develop)),
    ]),
  )
}

type NewRoom {
  NewRoom(name: String, play: Bool, seed: Option(Int))
}

fn new_room_decoder() -> decode.Decoder(NewRoom) {
  use name <- decode.optional_field("name", "ホスト", decode.string)
  use play <- decode.optional_field("play", True, decode.bool)
  use seed <- decode.optional_field("seed", None, decode.optional(decode.int))
  decode.success(NewRoom(name, play, seed))
}

fn create(cfg: Config, req: Request(Connection)) -> Response(ResponseData) {
  case is_host(req) {
    False -> json_resp(403, json.object([#("err", json.string("host_only"))]))
    True -> {
      let body = case mist.read_body(req, 10_000) {
        Ok(r) -> bit_array.to_string(r.body) |> result.unwrap("{}")
        Error(_) -> "{}"
      }
      let nr = json.parse(body, new_room_decoder()) |> result.unwrap(NewRoom("ホスト", True, None))
      // seed を指定できるのは開発モードで起動したときだけ
      let seed = case cfg.develop {
        True -> nr.seed
        False -> None
      }
      case process.call(cfg.registry, 3000, fn(r) { registry.Create(nr.name, nr.play, seed, r) }) {
        Ok(#(code, token)) ->
          json_resp(
            200,
            json.object([
              #("code", json.string(code)),
              #("pid", json.string("p1")),
              #("token", json.string(token)),
            ]),
          )
        Error(why) -> json_resp(503, json.object([#("err", json.string(why))]))
      }
    }
  }
}

fn lookup(cfg: Config, code: String) -> Option(Subject(room_actor.Msg)) {
  process.call(cfg.registry, 3000, fn(r) { registry.Lookup(code, r) })
}

fn room_exists(cfg: Config, code: String) -> Response(ResponseData) {
  case lookup(cfg, code) {
    Some(_) -> json_resp(200, json.object([#("code", json.string(string.uppercase(code)))]))
    None -> json_resp(404, json.object([#("err", json.string("no_room"))]))
  }
}

// ---- WebSocket ----

fn ws(cfg: Config, req: Request(Connection), code: String) -> Response(ResponseData) {
  case lookup(cfg, code) {
    None -> json_resp(404, json.object([#("err", json.string("no_room"))]))
    Some(room) ->
      mist.websocket(
        request: req,
        on_init: fn(_conn) {
          let out = process.new_subject()
          let id = util.unique()
          process.send(room, room_actor.Attach(id, out))
          let selector = process.new_selector() |> process.select(out)
          #(WsState(id, room), Some(selector))
        },
        handler: fn(state: WsState, msg, conn) {
          case msg {
            mist.Text(t) -> {
              process.send(state.room, room_actor.Client(state.id, t))
              mist.continue(state)
            }
            mist.Custom(s) -> {
              let _ = mist.send_text_frame(conn, s)
              mist.continue(state)
            }
            mist.Binary(_) -> mist.continue(state)
            mist.Closed | mist.Shutdown -> mist.stop()
          }
        },
        on_close: fn(state: WsState) { process.send(state.room, room_actor.Detach(state.id)) },
      )
  }
}

// ---- 静的ファイル ----

fn content_type(file: String) -> String {
  case string.split(file, ".") |> list.last {
    Ok("html") -> "text/html; charset=utf-8"
    Ok("js") | Ok("mjs") -> "text/javascript; charset=utf-8"
    Ok("css") -> "text/css; charset=utf-8"
    Ok("json") -> "application/json; charset=utf-8"
    Ok("svg") -> "image/svg+xml"
    Ok("png") -> "image/png"
    Ok("jpg") | Ok("jpeg") -> "image/jpeg"
    Ok("ico") -> "image/x-icon"
    Ok("wav") -> "audio/wav"
    Ok("mp3") -> "audio/mpeg"
    Ok("woff2") -> "font/woff2"
    Ok("txt") | Ok("md") -> "text/plain; charset=utf-8"
    _ -> "application/octet-stream"
  }
}

fn safe(segs: List(String)) -> Bool {
  list.all(segs, fn(s) { s != "" && !string.starts_with(s, ".") && !string.contains(s, "\\") })
}

fn has_ext(file: String) -> Bool {
  string.contains(file, ".")
}

fn send_file(cfg: Config, rel: String) -> Result(Response(ResponseData), Nil) {
  case simplifile.read_bits(cfg.web_dir <> "/" <> rel) {
    Ok(bits) ->
      Ok(
        response.new(200)
        |> response.set_header("content-type", content_type(rel))
        |> response.set_header("cache-control", "no-store")
        |> response.set_body(mist.Bytes(bytes_tree.from_bit_array(bits))),
      )
    Error(_) -> Error(Nil)
  }
}

/// web/ の中身を配る。`/`、`/screen/<コード>`、拡張子の無い道は index.html。拡張子つきで無ければ 404
fn static(cfg: Config, segs: List(String)) -> Response(ResponseData) {
  let last = list.last(segs) |> result.unwrap("")
  case safe(segs) {
    False -> text(404, "text/plain", "not found")
    True -> {
      let rel = case segs {
        [] -> "index.html"
        _ ->
          case has_ext(last) {
            True -> string.join(segs, "/")
            False -> "index.html"
          }
      }
      case send_file(cfg, rel) {
        Ok(r) -> r
        Error(_) -> text(404, "text/plain", "not found")
      }
    }
  }
}
