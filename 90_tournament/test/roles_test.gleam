import defs
import flow
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import room.{type Room}
import roles
import util

fn lobby(n_players: Int) -> Room {
  let r0 = room.new("TEST", "ホスト", True, 1, 0)
  list.fold(util.seq(2, n_players + 1), r0, fn(acc, i) {
    room.add_person(acc, "h" <> string.inspect(i), room.Player, False, 0).0
  })
}

fn code_of(r: Result(Room, #(String, String))) -> String {
  case r {
    Error(#(c, _)) -> c
    Ok(_) -> "ok"
  }
}

pub fn join_role_default_and_wish_test() {
  let r = lobby(3)
  assert roles.on_join(r, None) == room.Player
  assert roles.on_join(r, Some("player")) == room.Player
  assert roles.on_join(r, Some("spectator")) == room.Spectator
  assert roles.on_join(r, Some("???")) == room.Player
}

pub fn join_full_or_after_draw_is_spectator_test() {
  let full = lobby(defs.max_players)
  assert list.length(room.players(full)) == defs.max_players
  assert roles.on_join(full, Some("player")) == room.Spectator
  let assert Ok(drawn) = flow.draw(lobby(3), 0)
  assert roles.on_join(drawn, None) == room.Spectator
  assert roles.on_join(drawn, Some("player")) == room.Spectator
}

pub fn change_in_lobby_test() {
  let r = lobby(2)
  let assert Ok(r1) = roles.change(r, "p2", "spectator")
  let assert Ok(p2) = room.find(r1, "p2")
  assert p2.role == room.Spectator
  let assert Ok(r2) = roles.change(r1, "p2", "player")
  let assert Ok(p2b) = room.find(r2, "p2")
  assert p2b.role == room.Player
  // ホストも観戦に回れる
  let assert Ok(r3) = roles.change(r, "p1", "spectator")
  let assert Ok(h) = room.find(r3, "p1")
  assert h.role == room.Spectator
}

pub fn change_refused_test() {
  // 参加者が上限なら、観戦者は参加者になれない
  let #(r, p) = room.add_person(lobby(defs.max_players), "のぞき", room.Spectator, False, 0)
  assert code_of(roles.change(r, p.pid, "player")) == "players_full"
  // 抽選のあとは変えられない
  let assert Ok(drawn) = flow.draw(lobby(3), 0)
  assert code_of(roles.change(drawn, "p2", "spectator")) == "not_in_lobby"
  assert code_of(roles.change(lobby(2), "p2", "なにか")) == "bad_input"
}

/// 「もう一度」: 抽選で外れた・敗退した人は席に戻り、自分で選んだ観戦者は観戦のまま
pub fn again_keeps_chosen_spectators_test() {
  let assert Ok(r1) = roles.change(lobby(3), "p3", "spectator")
  let assert Ok(r2) = flow.draw(r1, 0)
  let r3 = flow.again(room.Room(..r2, phase: room.Finished), 0)
  let assert Ok(p3) = room.find(r3, "p3")
  assert p3.role == room.Spectator
  let assert Ok(p1) = room.find(r3, "p1")
  assert p1.role == room.Player
}
