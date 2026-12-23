//// 参加者 ⇄ 観戦者の選択。ロビーだけで切り替えられる(抽選のあとは変えられない)。
//// 入室時の希望(hi の role)も同じ規則で決める。room_actor はここを呼ぶだけの薄いつなぎ。

import defs
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import room.{type Room, type Role, Lobby, Player, Spectator}

/// 希望の文字列("player" | "spectator")を役にする。それ以外は None
pub fn parse(wish: String) -> Option(Role) {
  case wish {
    "player" -> Some(Player)
    "spectator" -> Some(Spectator)
    _ -> None
  }
}

fn seats_left(r: Room) -> Bool {
  list.length(room.players(r)) < defs.max_players
}

/// 入室したときの役。省略は「席があれば参加者」。観戦の希望はそのまま通る。
/// 抽選のあとに入った人・席が満員のときは、参加を望んでも観戦者
pub fn on_join(r: Room, wish: Option(String)) -> Role {
  let want = option.then(wish, parse)
  case want, r.phase == Lobby && seats_left(r) {
    Some(Spectator), _ -> Spectator
    _, True -> Player
    _, False -> Spectator
  }
}

/// ロビーでの切り替え。失敗は #(code, 画面に出す文言)
pub fn change(r: Room, pid: String, wish: String) -> Result(Room, #(String, String)) {
  case r.phase == Lobby, parse(wish), room.find(r, pid) {
    False, _, _ -> Error(#("not_in_lobby", "抽選のあとは、参加・観戦を変えられません"))
    _, None, _ -> Error(#("bad_input", "参加・観戦のどちらかを選んでください"))
    _, _, Error(_) -> Error(#("bad_input", "その人はいません"))
    True, Some(role), Ok(p) ->
      case role == Player && p.role != Player && !seats_left(r) {
        True -> Error(#("players_full", "参加者がいっぱいです(" <> int.to_string(defs.max_players) <> "人まで)"))
        False -> Ok(room.set_role(r, pid, role))
      }
  }
}

