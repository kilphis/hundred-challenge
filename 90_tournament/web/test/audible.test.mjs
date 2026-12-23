// node --test web/test/audible.test.mjs  (または web/ で node --test)
import test from "node:test";
import assert from "node:assert/strict";
import { audible, isInMatch } from "../audible.js";

const ms = [
  { id: "r0m0", state: "playing", a: { pid: "p0" }, b: { pid: "p1" } },
  { id: "r0m1", state: "playing", a: { pid: "p2" }, b: { pid: "p3" } },
  { id: "r0m2", state: "done", a: { pid: "p4" }, b: { pid: "p5" } },
];

// 立場 × 音の元の試合 × 画面に出している試合 → 鳴る/鳴らない
const mk = (pid, viewing, target) => audible({ target, mine: ms.some((m) => m.id === target && (m.a.pid === pid || m.b.pid === pid)), inMatch: isInMatch(ms, pid), viewing });
const cases = [
  // [立場, pid, 画面に出している試合, 音の元, 期待]
  ["参加者: 自分の試合", "p0", null, "r0m0", true],
  ["参加者: 自分の試合(観戦中の試合があっても)", "p0", "r0m1", "r0m0", true],
  ["参加者: 他の試合", "p0", null, "r0m1", false],
  ["参加者: 他の試合を見に行っていても(いまは試合中)", "p0", "r0m1", "r0m1", false],
  ["敗退者: 見ている試合", "p4", "r0m1", "r0m1", true],
  ["敗退者: 見ていない試合", "p4", "r0m1", "r0m0", false],
  ["敗退者: 何も見ていない", "p4", null, "r0m0", false],
  ["勝ち抜け待機: 見ている試合", "p5", "r0m0", "r0m0", true],
  ["勝ち抜け待機: 別の試合", "p5", "r0m0", "r0m1", false],
  ["観戦者(pid なし)", null, "r0m1", "r0m1", true],
  ["観戦者(pid なし): 別の試合", null, "r0m1", "r0m0", false],
  ["ホスト(出ていない): 別の試合", "h", "r0m0", "r0m1", false],
  ["大画面: 表だけで観戦ペインなし", null, null, "r0m0", false],
];
for (const [name, pid, viewing, target, want] of cases) test(`audible: ${name}`, () => assert.equal(mk(pid, viewing, target), want));

test("isInMatch: 進行中だけ数える", () => {
  assert.equal(isInMatch(ms, "p0"), true);
  assert.equal(isInMatch(ms, "p4"), false);
  assert.equal(isInMatch(ms, null), false);
  assert.equal(isInMatch(undefined, "p0"), false);
});

test("試合を終えた参加者は、自分の試合の決着音(mine)だけ鳴る", () => {
  assert.equal(audible({ target: "r0m2", mine: true, inMatch: false, viewing: null }), true);
  assert.equal(audible({ target: "r0m0", mine: false, inMatch: false, viewing: null }), false);
});
