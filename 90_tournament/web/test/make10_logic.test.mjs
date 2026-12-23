// node --test web/test/  メイクテンの規則。spec/make10_cases.json は Gleam のテストも読む(移植のずれの検出)
import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { replay, show, isTen, solve, newProblem, expr, tapToken, emptySel } from "../games/make10_logic.js";

const spec = JSON.parse(readFileSync(new URL("../../spec/make10_cases.json", import.meta.url), "utf8"));

for (const c of spec.cases) {
  test(`規則の表: ${c.name}`, () => {
    const xs = replay(c.nums, c.merges);
    if (c.result === null) return assert.equal(xs, null);
    assert.equal(xs.length, 1);
    assert.equal(show(xs[0]), c.result);
    assert.equal(isTen(xs), c.result === "10");
  });
}

test("1000問すべて solve が解を持ち、再生すると 10", () => {
  let seed = 7; const rand = () => ((seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648);
  for (let i = 0; i < 1000; i++) {
    const { nums, answer } = newProblem(rand);
    assert.ok(isTen(replay(nums, answer)), nums.join());
  }
});

test("solve: 分数が必要な組 1158 も解ける", () => { assert.ok(isTen(replay([1, 1, 5, 8], solve([1, 1, 5, 8])))); });
test("solve: 解けない組(1,1,1,1)は null", () => { assert.equal(solve([1, 1, 1, 1]), null); });

test("expr: Gleam と同じ形(最外のかっこだけ外す)", () => {
  assert.equal(expr([3, 7, 1, 1], [{ a: 0, o: "+", b: 1 }, { a: 0, o: "*", b: 1 }, { a: 0, o: "*", b: 1 }]), "(3 + 7) × (1 × 1)");
  assert.equal(expr([1, 2, 3, 4], [{ a: 1, o: "+", b: 1 }]), "");
});

test("tapToken: 3つの順序で同じ合体", () => {
  const run = (toks) => { let sel = emptySel(), m = null; for (const t of toks) ({ sel, merge: m } = tapToken(sel, t)); return m; };
  const n = (i) => ({ k: "num", i }), o = (v) => ({ k: "op", o: v });
  const want = { a: 3, o: "+", b: 1 };
  assert.deepEqual(run([n(3), o("+"), n(1)]), want);
  assert.deepEqual(run([o("+"), n(3), n(1)]), want);
  assert.deepEqual(run([n(3), n(1), o("+")]), want);
});

test("tapToken: 取り消し・演算子の入れ替え・3枚目の無視", () => {
  const n = (i) => ({ k: "num", i }), o = (v) => ({ k: "op", o: v });
  let r = tapToken(emptySel(), n(0)); r = tapToken(r.sel, n(0));
  assert.deepEqual(r.sel, emptySel());
  r = tapToken(emptySel(), o("+")); r = tapToken(r.sel, o("*"));
  assert.equal(r.sel.op, "*");
  r = tapToken(r.sel, n(2)); r = tapToken(r.sel, n(1));
  assert.deepEqual(r.merge, { a: 2, o: "*", b: 1 });
  r = tapToken(emptySel(), n(0)); r = tapToken(r.sel, n(1)); const before = r.sel; r = tapToken(r.sel, n(2));
  assert.deepEqual(r.sel, before); assert.equal(r.merge, null);
});
