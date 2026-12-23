//// 画面へ送る JSON(受け手ごと)。形は PROTOCOL.md。後出し防止の出口はここと games.view だけ。

import bracket.{type Match, Done, Playing, Ready, Waiting}
import defs
import games
import gleam/dict
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import link
import minigame
import room.{type Person, type Room}
import util

fn opt_pid(p: Option(String)) -> Json {
  json.nullable(p, json.string)
}

fn side_json(s: bracket.Side) -> Json {
  json.object([#("pid", opt_pid(s.pid)), #("from", json.string(s.from))])
}

fn mstate(s: bracket.MState) -> String {
  case s {
    Waiting -> "waiting"
    Ready -> "ready"
    Playing -> "playing"
    Done -> "done"
  }
}

fn match_json(r: Room, m: Match, me: String) -> Json {
  let game = case dict.get(r.games, m.id) {
    Ok(g) -> {
      // 自分の席なら本人用、そうでなければ観戦用
      let side = case m.a.pid == Some(me), m.b.pid == Some(me) {
        True, _ -> Some(0)
        _, True -> Some(1)
        _, _ -> None
      }
      games.view(g, side)
    }
    Error(_) -> json.null()
  }
  json.object([
    #("id", json.string(m.id)),
    #("round", json.int(m.round)),
    #("index", json.int(m.index)),
    #("a", side_json(m.a)),
    #("b", side_json(m.b)),
    #("next", case m.next {
      Some(#(id, side)) -> json.object([#("match", json.string(id)), #("side", json.int(side))])
      None -> json.null()
    }),
    #("state", json.string(mstate(m.state))),
    #("winner", json.nullable(m.winner, json.int)),
    #("reason", json.string(m.reason)),
    #("paused", json.bool(dict.has_key(r.away_since, m.id))),
    #("game", game),
    #("log", json.preprocessed_array(m.log)),
  ])
}

fn bracket_json(r: Room, me: String) -> Json {
  case r.bracket {
    None -> json.null()
    Some(br) ->
      json.object([
        #("size", json.int(br.size)),
        #("rounds", json.int(br.rounds)),
        #("names", json.array(list.map(util.seq(0, br.rounds), fn(i) { bracket.round_name(i, br.rounds) }), json.string)),
        #("matches", json.array(br.matches, fn(m) { match_json(r, m, me) })),
      ])
  }
}

fn person_json(p: Person, now: Int, extra: List(#(String, Json))) -> Json {
  json.object(list.append([
    #("pid", json.string(p.pid)),
    #("name", json.string(p.name)),
    #("color", json.int(p.color)),
    #("bot", json.bool(p.bot)),
    #("role", json.string(room.role_name(p.role))),
    #("away", json.bool(room.is_away(p, now))),
  ], extra))
}

/// ホストにだけ付ける、その人のつながり方(原因の診断用。画面側 web/diag.js が読む)
fn link_field(r: Room, x: Person) -> List(#(String, Json)) {
  case x.bot, dict.get(r.links, x.pid) {
    False, Ok(l) -> [#("link", link.to_json(l, x.last_seen))]
    _, _ -> []
  }
}

/// その人に送る state。host だけ claims が入る
pub fn state_json(r: Room, p: Person, now: Int) -> String {
  let is_host = p.pid == r.host_pid
  let claims = case is_host {
    True ->
      json.array(r.claims, fn(c) {
        json.object([
          #("conn", json.int(c.conn)),
          #("pid", json.string(c.pid)),
          #("name", json.string(room.name_of(r, c.pid))),
        ])
      })
    False -> json.array([], json.int)
  }
  json.object([
    #("t", json.string("state")),
    #("now", json.int(now)),
    #("code", json.string(r.code)),
    #("seq", json.int(r.seq)),
    #("phase", json.string(room.phase_name(r.phase))),
    #("hostPid", json.string(r.host_pid)),
    #("you", json.object([
      #("pid", json.string(p.pid)),
      #("role", json.string(room.role_name(p.role))),
      #("isHost", json.bool(is_host)),
    ])),
    #("settings", json.object([
      #("game", json.string(r.game_id)),
      #("maxPlayers", json.int(defs.max_players)),
      #("need", json.int(games.need_of(r.game_id))),
      #("moveSec", json.int(games.move_ms_of(r.game_id) / 1000)),
      #("awayWaitSec", json.int(defs.away_wait_ms / 1000)),
      #("options", json.array(games.options(r.game_id, r.opts), opt_json)),
    ])),
    #("people", json.array(r.people, fn(x) { person_json(x, now, case is_host { True -> link_field(r, x) False -> [] }) })),
    #("bracket", bracket_json(r, p.pid)),
    #("champion", opt_pid(r.champion)),
    #("watchers", json.int(list.count(r.people, fn(x) { x.role == room.Spectator }))),
    #("claims", claims),
    #("round", json.object([
      #("started", json.int(r.round_started)),
      #("nextStartAt", json.int(r.next_start_at)),
    ])),
  ])
  |> json.to_string
}

/// token も名前も無い接続に返す。名前の一覧から claim できるようにする
pub fn anon_json(r: Room, now: Int) -> String {
  json.object([
    #("t", json.string("anon")),
    #("phase", json.string(room.phase_name(r.phase))),
    #("people", json.array(
      list.filter(r.people, fn(x) { !x.bot }),
      fn(x) {
        json.object([
          #("pid", json.string(x.pid)),
          #("name", json.string(x.name)),
          #("role", json.string(room.role_name(x.role))),
          #("bot", json.bool(x.bot)),
          #("away", json.bool(room.is_away(x, now))),
        ])
      },
    )),
  ])
  |> json.to_string
}

pub fn hello_json(r: Room, p: Person, token: Option(String), now: Int) -> String {
  json.object([
    #("t", json.string("hello")),
    #("pid", json.string(p.pid)),
    #("token", json.nullable(token, json.string)),
    #("role", json.string(room.role_name(p.role))),
    #("isHost", json.bool(p.pid == r.host_pid)),
    #("now", json.int(now)),
  ])
  |> json.to_string
}

pub fn err_json(code: String, msg: String) -> String {
  json.object([#("t", json.string("err")), #("code", json.string(code)), #("msg", json.string(msg))])
  |> json.to_string
}

pub fn simple_json(t: String) -> String {
  json.object([#("t", json.string(t))]) |> json.to_string
}

/// 終了時に保存する記録(誰が・どの順で・何で勝ったか。手の履歴つき)
pub fn record_json(r: Room) -> String {
  json.object([
    #("code", json.string(r.code)),
    #("champion", json.nullable(r.champion, fn(pid) { json.string(room.name_of(r, pid)) })),
    #("people", json.array(r.people, fn(x) { person_json(x, 0, []) })),
    #("bracket", bracket_json(r, "")),
  ])
  |> json.to_string
}

/// ロビーで選べる設定の1項目(settings.options の要素)
fn opt_json(o: minigame.Opt) -> json.Json {
  json.object([
    #("key", json.string(o.key)),
    #("value", json.string(o.value)),
    #("choices", json.array(o.choices, fn(c) {
      json.object([#("id", json.string(c.id)), #("label", json.string(c.label))])
    })),
  ])
}
