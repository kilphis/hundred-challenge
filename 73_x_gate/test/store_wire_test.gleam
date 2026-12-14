import gate_core.{
  Allowed, BadMinutes, EmptyPurpose, Idle, Locked, NotIdle, Open, Shut, Waiting,
}
import gleam/list
import gleam/option.{None, Some}
import lines
import store.{Dev, Entry}
import wire.{Enter, Entered, Failed, Get, Reflect, Refused, Saved, Status}

// ---- store: 状態 ----

pub fn state_round_trips_test() {
  let states = [
    Idle,
    Allowed(1_800_000_300_000, "返信を1件だけ"),
    Locked(1_800_001_800_000),
  ]
  assert list.map(states, fn(s) { store.decode_state(store.encode_state(s)) })
    == states
}

pub fn state_survives_quotes_and_japanese_test() {
  let s = Allowed(5, "「調べもの」\"quoted\"\n改行")
  assert store.decode_state(store.encode_state(s)) == s
}

pub fn broken_state_falls_back_to_idle_test() {
  assert store.decode_state("") == Idle
  assert store.decode_state("not json") == Idle
  assert store.decode_state("{}") == Idle
  assert store.decode_state("{\"kind\":\"weird\"}") == Idle
  // 必要な欄が足りない
  assert store.decode_state("{\"kind\":\"locked\"}") == Idle
}

// ---- store: 開発用の差し替え ----

pub fn dev_defaults_test() {
  assert store.decode_dev("") == Dev(60_000, ["x.com", "twitter.com"])
  assert store.decode_dev("{}") == Dev(60_000, ["x.com", "twitter.com"])
}

pub fn dev_override_test() {
  assert store.decode_dev("{\"minute_ms\":1000,\"domains\":[\"fake-x.test\"]}")
    == Dev(1000, ["fake-x.test"])
  // 片方だけでもよい
  assert store.decode_dev("{\"minute_ms\":1000}")
    == Dev(1000, ["x.com", "twitter.com"])
}

pub fn dev_rejects_nonsense_test() {
  // 0 以下の分長・空のドメイン一覧は既定に戻す(0 で割らない・何も止めない状態にしない)
  assert store.decode_dev("{\"minute_ms\":0}")
    == Dev(60_000, ["x.com", "twitter.com"])
  assert store.decode_dev("{\"domains\":[]}")
    == Dev(60_000, ["x.com", "twitter.com"])
}

pub fn log_entry_test() {
  assert store.encode_log_entry(7, "a", 5)
    == "{\"at\":7,\"purpose\":\"a\",\"minutes\":5}"
}

// ---- wire ----

pub fn request_round_trips_test() {
  assert wire.decode_request(wire.encode_request(Get)) == Ok(Get)
  let enter = Enter("返信", 15)
  assert wire.decode_request(wire.encode_request(enter)) == Ok(enter)
  let reflect = Reflect(1_800_000_000_000, "できた\n次は「先に」書く")
  assert wire.decode_request(wire.encode_request(reflect)) == Ok(reflect)
}

pub fn unreadable_request_is_an_error_test() {
  assert wire.decode_request("") == Error(Nil)
  assert wire.decode_request("{\"type\":\"nope\"}") == Error(Nil)
  assert wire.decode_request("{\"type\":\"enter\"}") == Error(Nil)
  assert wire.decode_request("{\"type\":\"reflect\",\"at\":1}") == Error(Nil)
}

pub fn answer_round_trips_test() {
  let answers = [
    Status(Waiting, [5, 10, 15, 30], ["x.com", "twitter.com"], None),
    Status(Open(12, "調べもの"), [5, 10], ["fake-x.test"], None),
    Status(Shut(29), [], [], Some(Entry(7, "返信", 5, ""))),
    Status(Waiting, [5], [], Some(Entry(8, "調べもの", 10, "できた。\n次は\"先に\"書く"))),
    Entered,
    Saved,
    Refused(NotIdle),
    Refused(BadMinutes),
    Refused(EmptyPurpose),
    Failed,
  ]
  assert list.map(answers, fn(a) { wire.decode_answer(wire.encode_answer(a)) })
    == answers
}

pub fn unreadable_answer_is_failed_test() {
  assert wire.decode_answer("") == Failed
  assert wire.decode_answer("{\"answer\":\"???\"}") == Failed
}

// ---- store: ログ・ふり返り ----

pub fn log_reads_entries_with_and_without_reflection_test() {
  let raw =
    "[{\"at\":1,\"purpose\":\"a\",\"minutes\":5},"
    <> "{\"at\":2,\"purpose\":\"b\",\"minutes\":10,\"reflection\":\"できた\"}]"
  assert store.decode_log(raw)
    == [Entry(1, "a", 5, ""), Entry(2, "b", 10, "できた")]
  assert store.latest_entry(raw) == Some(Entry(2, "b", 10, "できた"))
}

pub fn log_is_empty_when_missing_or_broken_test() {
  assert store.decode_log("") == []
  assert store.decode_log("not json") == []
  assert store.decode_log("[]") == []
  assert store.latest_entry("") == None
  assert store.latest_entry("[]") == None
}

pub fn lines_candidates_test() {
  let ls =
    lines.decode(
      "{\"waiting\":[\"a\"],\"by_face\":{\"jito\":{\"waiting\":[\"b\"]}},\"night\":[\"n\"]}",
    )
  assert lines.candidates(ls, lines.Waiting, "jito", 12) == ["a", "b"]
  assert lines.candidates(ls, lines.Waiting, "yawn", 12) == ["a"]
  assert lines.candidates(ls, lines.Waiting, "yawn", 2) == ["a", "n"]
  assert lines.candidates(ls, lines.Shut, "jito", 2) == []
}
