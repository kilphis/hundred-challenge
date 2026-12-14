import gate_core.{
  Alert, Allow, Allowed, BadMinutes, Badge, Block, Calm, ClearAlarm, Config,
  EmptyPurpose, Idle, KickTabs, Locked, NotIdle, Open, SetAlarm, SetRule, Shut,
  Waiting,
}

const min = 60_000

// 1分 = 60_000ms、締め出し30分、選べるのは 5/10/15/30
fn cfg() {
  Config(minute_ms: min, lockout_minutes: 30, choices: [5, 10, 15, 30])
}

const t0 = 1_800_000_000_000

// ---- 待機 ----

pub fn idle_blocks_and_clears_test() {
  let #(state, effects) = gate_core.reconcile(Idle, t0, cfg())
  assert state == Idle
  assert effects == [SetRule(Block), ClearAlarm, Badge("", Calm)]
}

// ---- 許可を受ける ----

pub fn request_opens_for_the_chosen_minutes_test() {
  let assert Ok(#(state, effects)) =
    gate_core.request(Idle, t0, "返信を1件だけ", 5, cfg())
  assert state == Allowed(t0 + 5 * min, "返信を1件だけ")
  // ルールを外し、1分後に起こし、バッジに残りを出す
  assert effects == [SetRule(Allow), SetAlarm(t0 + min), Badge("5m", Calm)]
}

pub fn request_trims_the_purpose_test() {
  let assert Ok(#(Allowed(_, purpose), _)) =
    gate_core.request(Idle, t0, "  調べもの \n", 10, cfg())
  assert purpose == "調べもの"
}

pub fn request_refuses_empty_purpose_test() {
  assert gate_core.request(Idle, t0, "   ", 5, cfg()) == Error(EmptyPurpose)
  assert gate_core.request(Idle, t0, "", 5, cfg()) == Error(EmptyPurpose)
}

pub fn request_refuses_minutes_not_in_choices_test() {
  assert gate_core.request(Idle, t0, "x", 7, cfg()) == Error(BadMinutes)
  assert gate_core.request(Idle, t0, "x", 0, cfg()) == Error(BadMinutes)
  assert gate_core.request(Idle, t0, "x", 60, cfg()) == Error(BadMinutes)
  assert gate_core.request(Idle, t0, "x", -5, cfg()) == Error(BadMinutes)
}

pub fn request_refuses_unless_idle_test() {
  // 許可中の追加も、締め出し中の延長も受けない
  let allowed = Allowed(t0 + 5 * min, "a")
  let locked = Locked(t0 + 30 * min)
  assert gate_core.request(allowed, t0, "b", 5, cfg()) == Error(NotIdle)
  assert gate_core.request(locked, t0, "b", 5, cfg()) == Error(NotIdle)
}

// ---- 許可中 ----

pub fn allowed_counts_down_each_minute_test() {
  let state = Allowed(t0 + 5 * min, "a")
  let #(_, effects) = gate_core.reconcile(state, t0 + 2 * min, cfg())
  assert effects == [SetRule(Allow), SetAlarm(t0 + 3 * min), Badge("3m", Calm)]
}

pub fn remaining_minutes_round_up_test() {
  // あと61秒は「2m」、あと1ミリ秒でも「1m」(0m と出さない)
  let #(_, e1) = gate_core.reconcile(Allowed(t0 + 61_000, "a"), t0, cfg())
  assert e1 == [SetRule(Allow), SetAlarm(t0 + min), Badge("2m", Calm)]
  let #(_, e2) = gate_core.reconcile(Allowed(t0 + 1, "a"), t0, cfg())
  assert e2 == [SetRule(Allow), SetAlarm(t0 + 1), Badge("1m", Calm)]
}

pub fn last_alarm_is_the_deadline_not_a_minute_later_test() {
  let state = Allowed(t0 + 30_000, "a")
  let #(_, effects) = gate_core.reconcile(state, t0, cfg())
  assert effects == [SetRule(Allow), SetAlarm(t0 + 30_000), Badge("1m", Calm)]
}

// ---- 許可が切れる → 締め出し ----

pub fn allowed_expires_into_lockout_and_kicks_tabs_test() {
  let until = t0 + 5 * min
  let #(state, effects) = gate_core.reconcile(Allowed(until, "a"), until, cfg())
  // 締め出しは切れた瞬間から30分
  assert state == Locked(until + 30 * min)
  assert effects
    == [
      SetRule(Block),
      SetAlarm(until + min),
      Badge("30m", Alert),
      KickTabs,
    ]
}

pub fn lockout_starts_from_expiry_even_if_woken_late_test() {
  // アラームが遅れて 2分後に起きても、締め出しは切れた瞬間から数える
  let until = t0 + 5 * min
  let #(state, effects) =
    gate_core.reconcile(Allowed(until, "a"), until + 2 * min, cfg())
  assert state == Locked(until + 30 * min)
  assert effects
    == [
      SetRule(Block),
      SetAlarm(until + 3 * min),
      Badge("28m", Alert),
      KickTabs,
    ]
}

pub fn browser_closed_through_the_whole_lockout_goes_idle_test() {
  // 許可が切れ、締め出しも終わったあとに起きた = 待機。もう飛ばすタブは無い
  let until = t0 + 5 * min
  let #(state, effects) =
    gate_core.reconcile(Allowed(until, "a"), until + 31 * min, cfg())
  assert state == Idle
  assert effects == [SetRule(Block), ClearAlarm, Badge("", Calm)]
}

// ---- 締め出し ----

pub fn locked_blocks_and_counts_down_test() {
  let state = Locked(t0 + 30 * min)
  let #(next, effects) = gate_core.reconcile(state, t0 + 10 * min, cfg())
  assert next == state
  assert effects
    == [SetRule(Block), SetAlarm(t0 + 11 * min), Badge("20m", Alert)]
}

pub fn locked_ends_into_idle_test() {
  let until = t0 + 30 * min
  let #(state, effects) = gate_core.reconcile(Locked(until), until, cfg())
  assert state == Idle
  assert effects == [SetRule(Block), ClearAlarm, Badge("", Calm)]
}

// ---- 1本で通す ----

pub fn full_cycle_test() {
  // 開く → 5分許可 → 切れて30分締め出し → 明けて待機 → もう一度入れる
  let assert Ok(#(s1, _)) = gate_core.request(Idle, t0, "調べもの", 5, cfg())
  let #(s2, _) = gate_core.reconcile(s1, t0 + 5 * min, cfg())
  assert s2 == Locked(t0 + 35 * min)
  let #(s3, _) = gate_core.reconcile(s2, t0 + 35 * min, cfg())
  assert s3 == Idle
  let assert Ok(#(s4, _)) =
    gate_core.request(s3, t0 + 36 * min, "また調べもの", 10, cfg())
  assert s4 == Allowed(t0 + 46 * min, "また調べもの")
}

pub fn dev_scale_one_minute_is_one_second_test() {
  // 開発用の倍率(1分=1秒)でも同じ形で動く
  let dev =
    Config(minute_ms: 1000, lockout_minutes: 30, choices: [5, 10, 15, 30])
  let assert Ok(#(s, effects)) = gate_core.request(Idle, t0, "a", 5, dev)
  assert s == Allowed(t0 + 5000, "a")
  assert effects == [SetRule(Allow), SetAlarm(t0 + 1000), Badge("5m", Calm)]
  let #(locked, _) = gate_core.reconcile(s, t0 + 5000, dev)
  assert locked == Locked(t0 + 35_000)
}

// ---- ゲートページに見せる姿 ----

pub fn view_test() {
  assert gate_core.view(Idle, t0, cfg()) == Waiting
  assert gate_core.view(Allowed(t0 + 5 * min, "a"), t0 + min, cfg())
    == Open(4, "a")
  assert gate_core.view(Locked(t0 + 30 * min), t0, cfg()) == Shut(30)
}
