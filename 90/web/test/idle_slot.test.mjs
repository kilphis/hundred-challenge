// node --test web/test/idle_slot.test.mjs  (または web/ で node --test)
// 待機スロットを出す場所(idleWhere)の表。試合の最中・観戦中・敗退者・結果画面には出さない。
import test from "node:test";
import assert from "node:assert/strict";
import { idleWhere } from "../idle_where.js";

const cases = [
  // [名前, 入力, 期待]
  ["ロビー(参加者)", { phase: "lobby", role: "player" }, "lobby"],
  ["ロビー(観戦者)", { phase: "lobby", role: "spectator" }, "lobby"],
  ["勝ち抜け待機の盤面(選手・試合なし)", { phase: "running", mode: "bracket", role: "player" }, "bracket"],
  ["盤面でも敗退者には出さない", { phase: "running", mode: "bracket", role: "out" }, null],
  ["盤面でも観戦者には出さない", { phase: "running", mode: "bracket", role: "spectator" }, null],
  ["自分の試合の最中", { phase: "running", mode: "match", role: "player", myMatch: { paused: false } }, null],
  ["自分の試合の最中(paused 未定義)", { phase: "running", mode: "match", role: "player", myMatch: {} }, null],
  ["通信待ち(自分の試合が paused)", { phase: "running", mode: "match", role: "player", myMatch: { paused: true } }, "paused"],
  ["試合の観戦中", { phase: "running", mode: "watch", role: "player" }, null],
  ["敗退者の観戦中", { phase: "running", mode: "watch", role: "out" }, null],
  ["結果画面", { phase: "finished", mode: "result", role: "player" }, null],
  ["終了後はロビー扱いにしない", { phase: "finished", mode: "bracket", role: "player" }, null],
];
for (const [name, q, want] of cases) test(`idleWhere: ${name}`, () => assert.equal(idleWhere(q), want));
