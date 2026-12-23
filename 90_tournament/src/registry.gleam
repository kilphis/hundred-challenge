//// 部屋の受付。部屋コード → 部屋のアクター。部屋は工場型スーパーバイザの子(落ちても他の部屋に響かない・再起動しない)

import defs
import gleam/dict.{type Dict}
import gleam/erlang/process.{type Subject}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/otp/actor
import gleam/otp/factory_supervisor as factory
import gleam/string
import rng
import room_actor
import util

pub type Msg {
  Create(
    name: String,
    play: Bool,
    seed: Option(Int),
    reply: Subject(Result(#(String, String), String)),
  )
  Lookup(code: String, reply: Subject(Option(Subject(room_actor.Msg))))
  Count(reply: Subject(Int))
}

type Entry {
  Entry(pid: process.Pid, room: Subject(room_actor.Msg))
}

type Sup =
  factory.Supervisor(room_actor.Args, #(Subject(room_actor.Msg), String))

type Model {
  Model(sup: Sup, rooms: Dict(String, Entry))
}

pub fn start(sup: Sup) -> actor.StartResult(Subject(Msg)) {
  actor.new(Model(sup, dict.new()))
  |> actor.on_message(handle)
  |> actor.start
}

fn alive(m: Model) -> Dict(String, Entry) {
  dict.filter(m.rooms, fn(_, e) { process.is_alive(e.pid) })
}

const alphabet = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"

fn make_code(seed: Int, taken: Dict(String, Entry)) -> String {
  let #(chars, next) =
    list.fold(util.seq(0, 4), #([], seed), fn(acc, _) {
      let #(k, s) = rng.below(acc.1, string.length(alphabet))
      #([string.slice(alphabet, k, 1), ..acc.0], s)
    })
  let code = string.join(chars, "")
  case dict.has_key(taken, code) {
    True -> make_code(next + 1, taken)
    False -> code
  }
}

fn handle(m: Model, msg: Msg) -> actor.Next(Model, Msg) {
  case msg {
    Lookup(code, reply) -> {
      let found = case dict.get(m.rooms, string.uppercase(code)) {
        Ok(e) ->
          case process.is_alive(e.pid) {
            True -> Some(e.room)
            False -> None
          }
        Error(_) -> None
      }
      process.send(reply, found)
      actor.continue(m)
    }
    Count(reply) -> {
      let rooms = alive(m)
      process.send(reply, dict.size(rooms))
      actor.continue(Model(..m, rooms: rooms))
    }
    Create(name, play, seed, reply) -> {
      let rooms = alive(m)
      case dict.size(rooms) >= defs.max_rooms {
        True -> {
          process.send(reply, Error("room_full"))
          actor.continue(Model(..m, rooms: rooms))
        }
        False -> {
          let code = make_code(util.unique() + util.now_ms(), rooms)
          let s = case seed {
            Some(x) -> x
            None -> util.unique() * 7919 + util.now_ms()
          }
          case factory.start_child(m.sup, room_actor.Args(code, name, play, s)) {
            Ok(started) -> {
              let #(subject, token) = started.data
              process.send(reply, Ok(#(code, token)))
              actor.continue(Model(..m, rooms: dict.insert(rooms, code, Entry(started.pid, subject))))
            }
            Error(_) -> {
              process.send(reply, Error("start_failed"))
              actor.continue(Model(..m, rooms: rooms))
            }
          }
        }
      }
    }
  }
}
