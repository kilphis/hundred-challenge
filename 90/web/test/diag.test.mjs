import test from "node:test";
import assert from "node:assert/strict";
import { diagnose } from "../diag.js";

const L = (o) => ({ conns: 1, binds: 1, detachAt: 0, seenAt: 100_000, vis: "visible", visAt: 90_000, online: true, drop: null, ...o });
const P = (link, away = true) => ({ name: "a", away, bot: false, link });

test("切れていて、最後の報告が「裏」→ 裏に回ったまま切れた", () => {
  const d = diagnose(P(L({ conns: 0, vis: "hidden", detachAt: 105_000 })), 120_000);
  assert.equal(d.kind, "away"); assert.match(d.cause, /裏に回ったまま/); assert.match(d.notes[0], /15秒前から切れている/);
});
test("切れていて、回線なしの報告 → 回線", () => assert.match(diagnose(P(L({ conns: 0, online: false })), 120_000).cause, /回線なし/));
test("切れていて、表・回線ありだった → 瞬断/サーバー側", () => assert.match(diagnose(P(L({ conns: 0 })), 120_000).cause, /表だったのに/));
test("開いたまま信号なし+裏 → 節電", () => assert.match(diagnose(P(L({ vis: "hidden" })), 120_000).cause, /節電/));
test("開いたまま信号なし+表 → スリープ/固まり", () => assert.match(diagnose(P(L({})), 120_000).cause, /スリープ/));
test("生きているが裏 → 画面が裏", () => { const d = diagnose(P(L({ vis: "hidden" }), false), 120_000); assert.equal(d.kind, "hidden"); });
test("直前の切断の様子と再接続回数が notes に出る", () => {
  const d = diagnose(P(L({ binds: 3, drop: { at: 110_000, code: 1006, hidden: true, online: true, ms: 9000 } }), false), 120_000);
  assert.ok(d.notes.some((n) => /異常切断/.test(n))); assert.ok(d.notes.some((n) => /2回/.test(n)));
});
