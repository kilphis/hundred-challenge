import bracket.{Done, Playing}
import clock
import defs
import flow
import gleam/dict
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import link
import room.{type Room}
import util
import view

fn lobby_with_bots(n: Int, seed: Int) -> Room {
  let r = room.new("TEST", "ホスト", False, seed, 0)
  list.fold(util.seq(0, n), r, fn(acc, _) {
    let assert Ok(r2) = flow.add_bot(acc, 0)
    r2
  })
}

fn run_until_done(r: Room, t: Int, limit: Int) -> Room {
  case r.phase == room.Finished || t > limit {
    True -> r
    False -> run_until_done(clock.tick(r, t), t + defs.tick_ms, limit)
  }
}

/// ボットだけで、人数 2〜16 のどれでも優勝まで通る。実戦の試合は N-1 回
pub fn bots_play_to_the_end_test() {
  list.each([2, 3, 5, 6, 7, 8, 9, 13, 16], fn(n) {
    let assert Ok(r) = flow.draw(lobby_with_bots(n, 100 + n), 0)
    let done = run_until_done(r, 0, 600_000)
    assert done.phase == room.Finished
    let assert Some(br) = done.bracket
    assert list.all(br.matches, fn(m) { m.state == Done })
    let played = list.count(br.matches, fn(m) { m.reason != "bye" })
    assert played == n - 1
    let assert Some(champ) = done.champion
    assert room.find(done, champ) |> result_is_ok
  })
}

fn result_is_ok(r: Result(a, b)) -> Bool {
  case r {
    Ok(_) -> True
    Error(_) -> False
  }
}

/// 同じ seed なら同じ組み合わせ・同じ優勝者になる
pub fn same_seed_same_result_test() {
  let go = fn() {
    let assert Ok(r) = flow.draw(lobby_with_bots(8, 77), 0)
    run_until_done(r, 0, 600_000).champion
  }
  assert go() == go()
}

pub fn draw_needs_two_test() {
  let r = lobby_with_bots(1, 1)
  assert flow.draw(r, 0) == Error("too_few")
}

/// 画面が裏の人は抽選で席に座らない(観戦者になり、「もう一度」で戻る)。表の人だけで組む
pub fn draw_leaves_hidden_out_test() {
  let r0 = humans(3, 5)
  let hide = fn(r: Room, pid) { room.Room(..r, links: dict.insert(r.links, pid, link.Link(..link.new(), vis: "hidden"))) }
  let r1 = r0 |> hide("p3")
  let assert Ok(r2) = flow.draw(r1, 0)
  let assert Ok(p3) = room.find(r2, "p3")
  assert p3.role == room.Spectator
  assert list.length(room.players(r2)) == 2
  // 表の人が1人だけなら始められない
  assert flow.draw(r1 |> hide("p2"), 0) == Error("too_few")
}

/// 切断: 試合が止まり、待ち時間を過ぎると不戦敗。戻れば再開する
pub fn away_pause_and_forfeit_test() {
  let r0 = room.new("TEST", "あ", True, 5, 0)
  let #(r1, _) = room.add_person(r0, "い", room.Player, False, 0)
  let assert Ok(r2) = flow.draw(r1, 0)
  // ラウンド開始(両者は生きている)
  let t0 = defs.draw_hold_ms + 1
  let r3 = clock.tick(room.touch(room.touch(r2, "p1", t0), "p2", t0), t0)
  let assert Some(br) = r3.bracket
  let assert Ok(m) = bracket.find(br, "r0m0")
  assert m.state == Playing
  // p2 が12秒以上黙る
  let t1 = t0 + defs.away_ms + 1000
  let r4 = clock.tick(room.touch(r3, "p1", t1), t1)
  assert dict.has_key(r4.away_since, "r0m0")
  let paused_view = json.to_string(json.array(r4.pending, fn(j) { j }))
  assert string.contains(paused_view, "\"away\"")
  // 戻る
  let t2 = t1 + 2000
  let r5 = clock.tick(room.touch(room.touch(r4, "p1", t2), "p2", t2), t2)
  assert !dict.has_key(r5.away_since, "r0m0")
  // もう一度黙り、待ち時間を過ぎる
  let t3 = t2 + defs.away_ms + 1000
  let r6 = clock.tick(room.touch(r5, "p1", t3), t3)
  assert dict.has_key(r6.away_since, "r0m0")
  let t4 = t3 + defs.away_wait_ms + 1
  let r7 = clock.tick(room.touch(r6, "p1", t4), t4)
  assert r7.phase == room.Finished
  assert r7.champion == Some("p1")
  let assert Some(br2) = r7.bracket
  let assert Ok(m2) = bracket.find(br2, "r0m0")
  assert m2.reason == "forfeit"
}

/// view: 公開前の state に、相手の手が載らない(受け手ごと)
pub fn no_hand_in_state_before_reveal_test() {
  let r0 = room.new("TEST", "あ", True, 5, 0)
  let #(r1, _) = room.add_person(r0, "い", room.Player, False, 0)
  let assert Ok(r2) = flow.draw(r1, 0)
  let t0 = defs.draw_hold_ms + 1
  let r3 = clock.tick(room.touch(room.touch(r2, "p1", t0), "p2", t0), t0)
  let hand = json.parse("{\"op\":\"pick\",\"hand\":\"scissors\",\"n\":1}", decode.dynamic)
  let assert Ok(data) = hand
  let r4 = flow.input(r3, "p1", "r0m0", data, t0 + 10)
  let assert Ok(p1) = room.find(r4, "p1")
  let assert Ok(p2) = room.find(r4, "p2")
  assert string.contains(view.state_json(r4, p1, t0 + 20), "scissors")
  assert !string.contains(view.state_json(r4, p2, t0 + 20), "scissors")
}

// ---- メイクテン ----

fn make10_lobby(n: Int, seed: Int) -> Room {
  let assert Ok(r) = flow.set_game(lobby_with_bots(n, seed), "make10")
  r
}

pub fn set_game_test() {
  let r = lobby_with_bots(2, 1)
  assert r.game_id == "rps"
  assert flow.set_game(r, "nope") == Error("bad_input")
  let assert Ok(r2) = flow.set_game(r, "make10")
  assert r2.game_id == "make10"
  let assert Ok(r3) = flow.draw(r2, 0)
  assert flow.set_game(r3, "rps") == Error("not_in_lobby")
}

pub fn make10_settings_follow_game_test() {
  let r = make10_lobby(2, 1)
  let assert Ok(p) = room.find(r, r.host_pid)
  let j = view.state_json(r, p, 0)
  assert string.contains(j, "\"game\":\"make10\"")
  assert string.contains(j, "\"moveSec\":45")
  let p1 = lobby_with_bots(2, 1)
  let assert Ok(p2) = room.find(p1, p1.host_pid)
  assert string.contains(view.state_json(p1, p2, 0), "\"moveSec\":12")
}

/// ボット(と、動かないホスト)で、人数 2〜16 のどれでも優勝まで通る
pub fn make10_bots_play_to_the_end_test() {
  list.each([2, 3, 5, 8, 16], fn(n) {
    let assert Ok(r) = flow.draw(make10_lobby(n, 200 + n), 0)
    let done = run_until_done(r, 0, 900_000)
    assert done.phase == room.Finished
    let assert Some(br) = done.bracket
    assert list.all(br.matches, fn(m) { m.state == Done })
    assert list.count(br.matches, fn(m) { m.reason != "bye" }) == n - 1
  })
}

pub fn make10_same_seed_same_champion_test() {
  let go = fn() {
    let assert Ok(r) = flow.draw(make10_lobby(5, 91), 0)
    run_until_done(r, 0, 900_000).champion
  }
  assert go() == go()
}

// ---- 切断で止まらない(待たずに進める) ----

fn humans(n: Int, seed: Int) -> Room {
  let r0 = room.new("TEST", "h1", True, seed, 0)
  list.fold(util.seq(2, n + 1), r0, fn(acc, i) {
    room.add_person(acc, "h" <> string.inspect(i), room.Player, False, 0).0
  })
}

/// silent 以外の人は「いま見えた」ことにして、時計を進める
fn tick_but(r: Room, silent: List(String), t: Int) -> Room {
  let seen =
    list.fold(r.people, r, fn(acc, p) {
      case list.contains(silent, p.pid) {
        True -> acc
        False -> room.touch(acc, p.pid, t)
      }
    })
  clock.tick(seen, t)
}

fn state_of(r: Room, mid: String) -> bracket.MState {
  let assert Some(br) = r.bracket
  let assert Ok(m) = bracket.find(br, mid)
  m.state
}

/// 切断の猶予は、検出と合わせて 15 秒前後(待たない)
pub fn away_grace_is_short_test() {
  assert defs.away_ms + defs.away_wait_ms <= 16_000
}

/// 止まった試合(切断+ホストが「待つ」)があっても、他の試合の勝ち上がりで次のラウンドの試合が始まる
pub fn stalled_match_does_not_block_next_round_test() {
  let assert Ok(r1) = flow.draw(humans(8, 5), 0)
  let t0 = defs.draw_hold_ms + 1
  let r2 = tick_but(r1, [], t0)
  assert state_of(r2, "r0m3") == Playing
  let assert Some(br) = r2.bracket
  let assert Ok(m3) = bracket.find(br, "r0m3")
  let assert #(Some(pa), Some(pb)) = #(m3.a.pid, m3.b.pid)
  // r0m3 の2人が切れ、ホストは待つ。r0m0 と r0m1 は決着
  let r3 = flow.rule(r2, "r0m3", "wait", t0)
  let r4 = flow.rule(flow.rule(r3, "r0m0", "a", t0 + 10), "r0m1", "a", t0 + 10)
  let t1 = t0 + 10 + defs.round_hold_ms + defs.tick_ms
  let r5 = tick_but(r4, [pa, pb], t1)
  // 準々決勝が1試合止まっていても、準決勝の r1m0 は始まっている
  assert state_of(r5, "r1m0") == Playing
  assert state_of(r5, "r0m3") == Playing
  // 切断と分かると止まる。待つを選んだので、猶予を過ぎても不戦敗にならない
  let t2 = t0 + defs.away_ms + 1_000
  let r6 = tick_but(r5, [pa, pb], t2)
  assert dict.has_key(r6.away_since, "r0m3")
  let r7 = tick_but(r6, [pa, pb], t2 + 60_000)
  assert state_of(r7, "r0m3") == Playing
}

/// ホストが待つを選ばなければ、猶予(約15秒)を過ぎた止まった試合は不戦敗になり、次のラウンドへ進む
pub fn stalled_match_forfeits_and_round_advances_test() {
  let assert Ok(r1) = flow.draw(humans(8, 5), 0)
  let t0 = defs.draw_hold_ms + 1
  let r2 = tick_but(r1, [], t0)
  let assert Some(br) = r2.bracket
  let assert Ok(m3) = bracket.find(br, "r0m3")
  let assert #(Some(pa), Some(pb)) = #(m3.a.pid, m3.b.pid)
  let r3 = flow.rule(flow.rule(r2, "r0m0", "a", t0 + 10), "r0m1", "a", t0 + 10)
  // 切れたと分かった時刻から猶予(away_wait_ms)を過ぎると不戦敗
  let t1 = t0 + defs.away_ms + 1_000
  let r4 = tick_but(tick_but(r3, [pa, pb], t1), [pa, pb], t1 + defs.away_wait_ms + 1)
  let assert Some(br2) = r4.bracket
  let assert Ok(m3b) = bracket.find(br2, "r0m3")
  assert m3b.state == bracket.Done && m3b.reason == "forfeit"
  assert state_of(r4, "r1m0") == Playing
}

/// 開始の時点で切れている選手は待たずに不戦敗。戻れば同じ pid で観戦者(out)として画面を見られる
pub fn away_at_start_forfeits_and_returns_as_out_test() {
  let assert Ok(r1) = flow.draw(humans(2, 5), 0)
  // 開始時刻を過ぎて、p2 だけが 8 秒以上黙っている
  let t = defs.away_ms + 2_000
  let r2 = tick_but(r1, ["p2"], t)
  assert r2.phase == room.Finished && r2.champion == Some("p1")
  let assert Some(br) = r2.bracket
  let assert Ok(m) = bracket.find(br, "r0m0")
  assert m.reason == "forfeit"
  assert !dict.has_key(r2.away_since, "r0m0")
  assert string.contains(json.to_string(json.array(r2.pending, fn(j) { j })), "\"forfeit\"")
  // 戻る: 席には戻れないが観戦者として見られる
  let r3 = room.touch(r2, "p2", t + 5_000)
  let assert Ok(p2) = room.find(r3, "p2")
  assert string.contains(view.state_json(r3, p2, t + 5_000), "\"you\":{\"pid\":\"p2\",\"role\":\"out\"")
}

/// 全員が切れていても、試合は止まらず優勝まで進む(止まる人がいない)
pub fn everyone_away_still_finishes_test() {
  let assert Ok(r1) = flow.draw(humans(4, 5), 0)
  let r2 = run_until_done(r1, defs.draw_hold_ms, 600_000)
  // 誰も touch しない(全員 last_seen=0 のまま)。人間だけの部屋でも優勝が決まる
  assert r2.phase == room.Finished
  assert r2.champion != None
}

/// 抽選の前に、切れている人は外して観戦者にする。来る人が2人に満たなければ組めない
pub fn draw_leaves_out_away_players_test() {
  let r0 = humans(3, 5)
  let t = 30_000
  let r1 = room.touch(room.touch(r0, "p1", t), "p2", t)
  let assert Ok(r2) = flow.draw(r1, t)
  let assert Some(br) = r2.bracket
  assert list.length(br.matches) == 1
  let assert Ok(p3) = room.find(r2, "p3")
  assert p3.role == room.Spectator
  assert flow.draw(room.touch(r0, "p1", t), t) == Error("too_few")
}
