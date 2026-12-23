//// 部屋の型と、人の出入り(純関数)。試合の進行は flow.gleam、画面へ送る JSON は view.gleam。

import bracket.{type Bracket}
import defs
import games.{type Game}
import link.{type Link}
import gleam/dict.{type Dict}
import gleam/int
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None}
import gleam/string
import util

pub type Role {
  /// 勝ち残っている選手(ロビーでは参加者)
  Player
  /// 敗退した人(観戦者の一種)
  Out
  /// 最初から観戦(受付のあとに入った人)
  Spectator
}

pub type Person {
  Person(
    pid: String,
    name: String,
    color: Int,
    bot: Bool,
    role: Role,
    token: String,
    last_seen: Int,
  )
}

pub type Phase {
  Lobby
  Running
  Finished
}

/// token を失った人が「これは私」と申し出て、ホストの承認を待っている状態
pub type Claim {
  Claim(conn: Int, pid: String)
}

pub type Room {
  Room(
    code: String,
    phase: Phase,
    host_pid: String,
    people: List(Person),
    next_pid: Int,
    bracket: Option(Bracket),
    games: Dict(String, Game),
    /// 試合ごとの、切断で止まった時刻
    away_since: Dict(String, Int),
    seq: Int,
    /// まだ画面へ送っていない cue(新しい順)
    pending: List(Json),
    rng: Int,
    /// 開始済みの最後のラウンド(-1 = まだ)。最初にそのラウンドの試合が始まったとき roundStart を出す
    round_started: Int,
    /// 開始待ちの試合のうち、いちばん早い開始時刻(0 = 予定なし)。画面のカウントダウン用
    next_start_at: Int,
    /// 試合ごとの開始時刻。両者がそろった(Ready)試合は、勝ち上がりの演出を見せたあと、この時刻に自分の試合だけ始まる
    ready_at: Dict(String, Int),
    /// ホストが「待つ」を選んだ試合。切断の不戦敗の猶予を打ち切らず、戻るまで止める
    waiting: List(String),
    champion: Option(String),
    claims: List(Claim),
    /// 人ごとのつながり方の記録(ホストの診断用。ボットは持たない)
    links: Dict(String, Link),
    created: Int,
    /// 終了時の記録を保存したか
    saved: Bool,
    game_id: String,
    /// ロビーで選んだゲームごとの設定(例 deck → 単語帳の id)。「もう一度」でも残る
    opts: Dict(String, String),
    /// 大会ごとの乱数(組み合わせを決めたとき)。大会内の全試合に同じ値を渡す
    tseed: Int,
  )
}

pub fn new(code: String, host_name: String, host_plays: Bool, seed: Int, now: Int) -> Room {
  let room =
    Room(
      code: code,
      phase: Lobby,
      host_pid: "p1",
      people: [],
      next_pid: 1,
      bracket: None,
      games: dict.new(),
      away_since: dict.new(),
      seq: 0,
      pending: [],
      rng: seed,
      round_started: -1,
      next_start_at: 0,
      ready_at: dict.new(),
      waiting: [],
      champion: None,
      claims: [],
      links: dict.new(),
      created: now,
      saved: False,
      game_id: "rps",
      opts: dict.new(),
      tseed: 0,
    )
  let role = case host_plays {
    True -> Player
    False -> Spectator
  }
  add_person(room, host_name, role, False, now).0
}

pub fn find(room: Room, pid: String) -> Result(Person, Nil) {
  list.find(room.people, fn(p) { p.pid == pid })
}

pub fn by_token(room: Room, token: String) -> Result(Person, Nil) {
  list.find(room.people, fn(p) { p.token == token })
}

pub fn name_of(room: Room, pid: String) -> String {
  case find(room, pid) {
    Ok(p) -> p.name
    Error(_) -> "?"
  }
}

/// 画面が裏に回っている(画面の報告。ボットや未報告は False)。抽選では席に座らせない
pub fn is_hidden(room: Room, p: Person) -> Bool {
  case dict.get(room.links, p.pid) {
    Ok(l) -> !p.bot && l.vis == "hidden"
    Error(_) -> False
  }
}

/// 切断中か。ボットは常に接続中。画面が5秒ごとに送る hb が途切れると切断とみなす
pub fn is_away(p: Person, now: Int) -> Bool {
  !p.bot && now - p.last_seen > defs.away_ms
}

pub fn players(room: Room) -> List(Person) {
  list.filter(room.people, fn(p) { p.role == Player })
}

fn clean_name(name: String) -> String {
  let n = string.trim(name) |> string.slice(0, defs.name_max)
  case n {
    "" -> "名無し"
    _ -> n
  }
}

fn unique_name(room: Room, name: String, k: Int) -> String {
  let cand = case k {
    1 -> name
    _ -> name <> int.to_string(k)
  }
  case list.any(room.people, fn(p) { p.name == cand }) {
    True -> unique_name(room, name, k + 1)
    False -> cand
  }
}

/// 人を足す。pid と token はここで発行する(席は接続順でなく pid に紐づく)
pub fn add_person(room: Room, name: String, role: Role, bot: Bool, now: Int) -> #(Room, Person) {
  let pid = "p" <> int.to_string(room.next_pid)
  let person =
    Person(
      pid: pid,
      name: unique_name(room, clean_name(name), 1),
      color: list.length(room.people),
      bot: bot,
      role: role,
      token: util.rand_hex(16),
      last_seen: now,
    )
  #(Room(..room, people: list.append(room.people, [person]), next_pid: room.next_pid + 1), person)
}

pub fn update_person(room: Room, pid: String, f: fn(Person) -> Person) -> Room {
  Room(
    ..room,
    people: list.map(room.people, fn(p) {
      case p.pid == pid {
        True -> f(p)
        False -> p
      }
    }),
  )
}

pub fn touch(room: Room, pid: String, now: Int) -> Room {
  update_person(room, pid, fn(p) { Person(..p, last_seen: now) })
}

pub fn set_role(room: Room, pid: String, role: Role) -> Room {
  update_person(room, pid, fn(p) { Person(..p, role: role) })
}

/// 新しい token を発行して返す(claim の承認のあと。古い token は使えなくなる)
pub fn reissue(room: Room, pid: String) -> #(Room, String) {
  let t = util.rand_hex(16)
  #(update_person(room, pid, fn(p) { Person(..p, token: t) }), t)
}

pub fn remove_person(room: Room, pid: String) -> Room {
  Room(..room, people: list.filter(room.people, fn(p) { p.pid != pid }))
}

/// 演出のきっかけを積む。seq は部屋の通し番号
pub fn emit(room: Room, kind: String, data: List(#(String, Json)), now: Int) -> Room {
  let seq = room.seq + 1
  let cue =
    json.object([
      #("t", json.string("cue")),
      #("seq", json.int(seq)),
      #("type", json.string(kind)),
      #("at", json.int(now)),
      ..data
    ])
  Room(..room, seq: seq, pending: [cue, ..room.pending])
}

pub fn role_name(r: Role) -> String {
  case r {
    Player -> "player"
    Out -> "out"
    Spectator -> "spectator"
  }
}

pub fn phase_name(p: Phase) -> String {
  case p {
    Lobby -> "lobby"
    Running -> "running"
    Finished -> "finished"
  }
}
