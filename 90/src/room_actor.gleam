//// 1部屋 = 1つの OTP アクター。部屋の状態(Room)を持ち、接続(WebSocket)から来たメッセージを
//// 順に処理して、全員へ cue と state を送る。時間は Tick(defs.tick_ms ごと)で進める。

import defs
import clock
import flow
import gleam/dict.{type Dict}
import gleam/erlang/process.{type Subject}
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/otp/actor
import gleam/result
import link
import proto
import roles
import room.{type Room, Room}
import simplifile
import study
import util
import view

pub type Msg {
  Attach(id: Int, out: Subject(String))
  Detach(id: Int)
  Client(id: Int, text: String)
  Tick
}

type Conn {
  Conn(out: Subject(String), pid: Option(String))
}

type Model {
  Model(
    room: Room,
    conns: Dict(Int, Conn),
    me: Subject(Msg),
    away_sig: List(String),
    last_activity: Int,
  )
}

pub type Args {
  Args(code: String, host_name: String, host_plays: Bool, seed: Int)
}

/// 部屋を起動する。返り値は #(部屋への宛先, ホストの秘密 token)
pub fn start(args: Args) -> actor.StartResult(#(Subject(Msg), String)) {
  actor.new_with_initialiser(1000, fn(me) {
    let now = util.now_ms()
    let r = room.new(args.code, args.host_name, args.host_plays, args.seed, now)
    case room.find(r, r.host_pid) {
      Error(_) -> Error("host missing")
      Ok(host) -> {
        process.send_after(me, defs.tick_ms, Tick)
        Ok(
          actor.initialised(Model(r, dict.new(), me, [], now))
          |> actor.returning(#(me, host.token)),
        )
      }
    }
  })
  |> actor.on_message(handle)
  |> actor.start
}

fn handle(m: Model, msg: Msg) -> actor.Next(Model, Msg) {
  let now = util.now_ms()
  case msg {
    Attach(id, out) -> actor.continue(Model(..m, conns: dict.insert(m.conns, id, Conn(out, None))))
    Detach(id) -> {
      let conns = dict.delete(m.conns, id)
      let r0 = case dict.get(m.conns, id) {
        Ok(Conn(_, Some(pid))) -> edit_link(m.room, pid, fn(l) { link.detached(l, count_conns(conns, pid), now) })
        _ -> m.room
      }
      let r = Room(..r0, claims: list.filter(r0.claims, fn(c) { c.conn != id }))
      actor.continue(finish(Model(..m, room: r, conns: conns), True, now))
    }
    Client(id, text) -> {
      let #(m2, changed) = on_client(m, id, text, now)
      actor.continue(finish(m2, changed, now))
    }
    Tick -> {
      process.send_after(m.me, defs.tick_ms, Tick)
      let idle = dict.size(m.conns) == 0 && now - m.last_activity > defs.room_idle_ms
      case idle {
        True -> actor.stop()
        False -> {
          let r2 = clock.tick(m.room, now)
          actor.continue(finish(Model(..m, room: r2), r2 != m.room, now))
        }
      }
    }
  }
}

fn away_sig(r: Room, now: Int) -> List(String) {
  r.people |> list.filter(fn(p) { room.is_away(p, now) }) |> list.map(fn(p) { p.pid })
}

/// 変化があれば全員へ送る。優勝していれば記録を保存する
fn finish(m: Model, changed: Bool, now: Int) -> Model {
  let sig = away_sig(m.room, now)
  let m1 = save_record(m)
  case changed || sig != m.away_sig || m1.room.pending != [] {
    False -> m1
    True -> broadcast(Model(..m1, away_sig: sig), now)
  }
}

fn save_record(m: Model) -> Model {
  case m.room.phase, m.room.saved {
    room.Finished, False -> {
      let _ = simplifile.create_directory_all("results")
      let _ = simplifile.write("results/" <> m.room.code <> ".json", view.record_json(m.room))
      Model(..m, room: Room(..m.room, saved: True))
    }
    _, _ -> m
  }
}

/// cue を先に(積んだ順)、そのあと state。受け手ごとに state を作る
fn broadcast(m: Model, now: Int) -> Model {
  let cues = list.reverse(m.room.pending) |> list.map(json.to_string)
  dict.to_list(m.conns)
  |> list.each(fn(entry) {
    let conn = entry.1
    case conn.pid {
      None -> Nil
      Some(pid) ->
        case room.find(m.room, pid) {
          Error(_) -> Nil
          Ok(p) -> {
            list.each(cues, fn(c) { process.send(conn.out, c) })
            process.send(conn.out, view.state_json(m.room, p, now))
          }
        }
    }
  })
  Model(..m, room: Room(..m.room, pending: []))
}

fn say(conn: Conn, text: String) -> Nil {
  process.send(conn.out, text)
}

fn link_of(r: Room, pid: String) -> link.Link {
  dict.get(r.links, pid) |> result.unwrap(link.new())
}

fn put_link(r: Room, pid: String, l: link.Link) -> Room {
  Room(..r, links: dict.insert(r.links, pid, l))
}

fn edit_link(r: Room, pid: String, f: fn(link.Link) -> link.Link) -> Room {
  put_link(r, pid, f(link_of(r, pid)))
}

fn count_conns(conns: Dict(Int, Conn), pid: String) -> Int {
  dict.values(conns) |> list.count(fn(c) { c.pid == Some(pid) })
}

fn bind(m: Model, id: Int, pid: String) -> Model {
  let conns =
    dict.to_list(m.conns)
    |> list.fold(m.conns, fn(acc, entry) {
      let #(cid, c) = entry
      case cid == id, c.pid == Some(pid) {
        True, _ -> dict.insert(acc, cid, Conn(..c, pid: Some(pid)))
        False, True -> {
          say(c, view.simple_json("replaced"))
          dict.insert(acc, cid, Conn(..c, pid: None))
        }
        _, _ -> acc
      }
    })
  let room = edit_link(m.room, pid, fn(l) { link.bound(l, count_conns(conns, pid)) })
  Model(..m, conns: conns, room: room)
}

fn on_client(m: Model, id: Int, text: String, now: Int) -> #(Model, Bool) {
  case dict.get(m.conns, id) {
    Error(_) -> #(m, False)
    Ok(conn) -> {
      let m1 = Model(..m, last_activity: now)
      case proto.parse(text) {
        Error(_) -> {
          say(conn, view.err_json("bad_input", "読めないメッセージです"))
          #(m1, False)
        }
        Ok(msg) -> {
          // 何か届いたら、その人は生きている
          let m2 = case conn.pid {
            Some(pid) -> Model(..m1, room: room.touch(m1.room, pid, now))
            None -> m1
          }
          dispatch(m2, id, conn, msg, now)
        }
      }
    }
  }
}

fn dispatch(m: Model, id: Int, conn: Conn, msg: proto.Msg, now: Int) -> #(Model, Bool) {
  case msg, conn.pid {
    proto.Hb(vis, on), Some(pid) -> {
      let #(l, changed) = link.report(link_of(m.room, pid), vis, on, now)
      #(Model(..m, room: put_link(m.room, pid, l)), changed)
    }
    proto.Diag(code, hidden, on, ms), Some(pid) ->
      #(Model(..m, room: edit_link(m.room, pid, fn(l) { link.dropped(l, code, hidden, on, ms, now) })), True)
    proto.Follow, _ -> #(m, False)
    proto.Study, Some(pid) -> {
      say(conn, study.for_player(m.room, pid, now))
      #(m, False)
    }
    proto.Hi(token, name, role), _ -> on_hi(m, id, conn, token, name, role, now)
    proto.SetRole(wish), Some(pid) -> on_setrole(m, conn, pid, wish)
    proto.Claim(pid), None -> on_claim(m, id, conn, pid)
    proto.In(mid, data), Some(pid) -> #(Model(..m, room: flow.input(m.room, pid, mid, data, now)), True)
    proto.Host(op, mid, action, pid, cid, key), Some(me) ->
      case me == m.room.host_pid {
        True -> on_host(m, conn, op, mid, action, pid, cid, key, now)
        False -> {
          say(conn, view.err_json("host_only", "ホストだけの操作です"))
          #(m, False)
        }
      }
    _, _ -> #(m, False)
  }
}

fn on_hi(m: Model, id: Int, conn: Conn, token: Option(String), name: Option(String), wish: Option(String), now: Int) -> #(Model, Bool) {
  let by_token = case token {
    Some(t) -> room.by_token(m.room, t)
    None -> Error(Nil)
  }
  case by_token, name {
    Ok(p), _ -> {
      let r = room.touch(m.room, p.pid, now)
      let m2 = bind(Model(..m, room: r), id, p.pid)
      say(conn, view.hello_json(r, p, None, now))
      #(m2, True)
    }
    Error(_), Some(n) -> join(m, id, conn, n, wish, now)
    Error(_), None -> {
      case token {
        Some(_) -> say(conn, view.err_json("bad_token", "この部屋では使えない token です"))
        None -> Nil
      }
      say(conn, view.anon_json(m.room, now))
      #(m, False)
    }
  }
}

fn join(m: Model, id: Int, conn: Conn, name: String, wish: Option(String), now: Int) -> #(Model, Bool) {
  case list.length(m.room.people) >= defs.max_people {
    True -> {
      say(conn, view.err_json("room_full", "この部屋はいっぱいです"))
      #(m, False)
    }
    False -> {
      let role = roles.on_join(m.room, wish)
      let #(r, p) = room.add_person(m.room, name, role, False, now)
      let m2 = bind(Model(..m, room: r), id, p.pid)
      say(conn, view.hello_json(r, p, Some(p.token), now))
      #(m2, True)
    }
  }
}

fn on_setrole(m: Model, conn: Conn, pid: String, wish: String) -> #(Model, Bool) {
  case roles.change(m.room, pid, wish) {
    Ok(r) -> #(Model(..m, room: r), True)
    Error(#(code, msg)) -> {
      say(conn, view.err_json(code, msg))
      #(m, False)
    }
  }
}

fn on_claim(m: Model, id: Int, conn: Conn, pid: String) -> #(Model, Bool) {
  case room.find(m.room, pid) {
    Ok(p) if !p.bot && pid != m.room.host_pid -> {
      let claims = [room.Claim(id, pid), ..list.filter(m.room.claims, fn(c) { c.conn != id })]
      say(conn, json.to_string(json.object([#("t", json.string("claim_pending")), #("pid", json.string(pid))])))
      #(Model(..m, room: Room(..m.room, claims: claims)), True)
    }
    _ -> {
      say(conn, view.err_json("bad_input", "その人には戻れません"))
      #(m, False)
    }
  }
}

fn on_host(m: Model, conn: Conn, op: String, mid: String, action: String, pid: String, cid: Int, key: String, now: Int) -> #(Model, Bool) {
  let fail = fn(code: String, msg: String) {
    say(conn, view.err_json(code, msg))
    #(m, False)
  }
  case op {
    "draw" ->
      case flow.draw(m.room, now) {
        Ok(r) -> #(Model(..m, room: r), True)
        Error(code) -> fail(code, "組み合わせを決められません")
      }
    "rule" -> #(Model(..m, room: flow.rule(m.room, mid, action, now)), True)
    "setgame" ->
      case flow.set_game(m.room, action) {
        Ok(r) -> #(Model(..m, room: r), True)
        Error(code) -> fail(code, "ゲームを選べません")
      }
    "setopt" ->
      case flow.set_opt(m.room, key, action) {
        Ok(r) -> #(Model(..m, room: r), True)
        Error(code) -> fail(code, "設定を選べません")
      }
    "addbot" ->
      case flow.add_bot(m.room, now) {
        Ok(r) -> #(Model(..m, room: r), True)
        Error(code) -> fail(code, "ボットを足せません")
      }
    "rmbot" | "kick" -> {
      let m2 = Model(..m, room: flow.remove_person(m.room, pid))
      let m3 = unbind_pid(m2, pid, "kicked")
      #(m3, True)
    }
    "again" -> #(Model(..m, room: flow.again(m.room, now)), True)
    "approve" ->
      case list.find(m.room.claims, fn(c) { c.conn == cid }), dict.get(m.conns, cid) {
        Ok(c), Ok(target) ->
          case room.find(m.room, c.pid) {
            Ok(p) -> {
              let #(r, tok) = room.reissue(m.room, p.pid)
              let r2 = Room(..r, claims: list.filter(r.claims, fn(x) { x.conn != cid }))
              let m2 = bind(Model(..m, room: r2), cid, p.pid)
              say(target, view.hello_json(r2, p, Some(tok), now))
              #(m2, True)
            }
            Error(_) -> #(m, False)
          }
        _, _ -> #(m, False)
      }
    "deny" -> {
      case dict.get(m.conns, cid) {
        Ok(target) -> say(target, view.simple_json("claim_denied"))
        Error(_) -> Nil
      }
      #(Model(..m, room: Room(..m.room, claims: list.filter(m.room.claims, fn(x) { x.conn != cid }))), True)
    }
    _ -> fail("bad_input", "知らない操作です")
  }
}

/// その pid に結びついた接続を外し、理由を伝える
fn unbind_pid(m: Model, pid: String, why: String) -> Model {
  let conns =
    dict.to_list(m.conns)
    |> list.fold(m.conns, fn(acc, entry) {
      let #(cid, c) = entry
      case c.pid == Some(pid) {
        True -> {
          say(c, view.simple_json(why))
          dict.insert(acc, cid, Conn(..c, pid: None))
        }
        False -> acc
      }
    })
  Model(..m, conns: conns)
}
