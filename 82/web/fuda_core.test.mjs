import assert from 'node:assert/strict';
import {
  initialState, withHold, deck, dims, size, cells, ones, cellKey, diffCells,
  reorder, dropCard, peekOp, makeQuiz, checkAnswer,
} from './fuda_core.js';

let n = 0;
const t = (name, fn) => { fn(); n++; console.log('ok', name); };
const so = (s) => [size(s), ones(s)];
const lcg = (seed) => () => (seed = (seed * 1664525 + 1013904223) >>> 0) / 4294967296;

const s0 = initialState();
const sA = withHold(s0, 2, 0, true);
const sAB = withHold(sA, 2, 1, true);
const sABC = withHold(sAB, 2, 2, true);

t('初期状態は 8 / 1点2', () => {
  assert.deepEqual(so(s0), [8, 2]);
  assert.deepEqual(dims(s0), [2, 2, 2]);
  assert.equal(cells(s0).length, 8);
});
t('withHold は元を変えない', () => {
  assert.deepEqual(so(s0), [8, 2]);
  assert.equal(s0.hold[2][0], false);
});
t('Aに黄 → 12 / 2', () => assert.deepEqual(so(sA), [12, 2]));
t('Bにも黄 → 18 / 2', () => assert.deepEqual(so(sAB), [18, 2]));
t('3人が黄 → 27 / 3', () => assert.deepEqual(so(sABC), [27, 3]));
t('cells は辞書順で v が正しい', () => {
  const cs = cells(sA);
  assert.equal(cs.length, 12);
  assert.deepEqual(cs.map((c) => [c.i, c.j, c.k]), [...cs.map((c) => [c.i, c.j, c.k])].sort((a, b) => a[0] - b[0] || a[1] - b[1] || a[2] - b[2]));
  assert.equal(cs.filter((c) => c.v).length, 2);
});
t('reorder は size/ones 不変・並びだけ変わる', () => {
  const r = reorder(sA, 0, 0, 2);
  assert.ok(r.ok);
  assert.deepEqual(so(r.state), [12, 2]);
  assert.deepEqual(deck(r.state, 0), [2, 1, 0]);
  assert.deepEqual(deck(sA, 0), [0, 1, 2]);
  assert.equal(reorder(sA, 0, 0, 3).ok, false);
  assert.equal(reorder(sA, 0, -1, 1).ok, false);
});
t('dropCard 黄を捨てる → 縮む・ones 同じ', () => {
  const r = dropCard(sA, 0, 2);
  assert.ok(r.ok);
  assert.deepEqual(r.before, { size: 12, ones: 2 });
  assert.deepEqual(r.after, { size: 8, ones: 2 });
  assert.match(r.message, /変わらない/);
});
t('dropCard 赤を捨てる → ones 減', () => {
  const r = dropCard(s0, 0, 0);
  assert.deepEqual(r.before, { size: 8, ones: 2 });
  assert.deepEqual(r.after, { size: 4, ones: 1 });
  assert.match(r.message, /減った/);
});
t('dropCard 持っていない色は ok:false', () => assert.equal(dropCard(s0, 0, 2).ok, false));
t('diffCells 黄を足すと added は全て v=0', () => {
  const d = diffCells(s0, sA);
  assert.equal(d.added.length, 4);
  assert.equal(d.addedOnes, 0);
  assert.deepEqual(d.removed, []);
  const keys = new Map(cells(sA).map((c) => [cellKey(c), c]));
  for (const k of d.added) assert.equal(keys.get(k).v, 0);
  assert.equal(diffCells(sAB, sABC).addedOnes, 1);
  assert.equal(diffCells(sA, s0).removed.length, 4);
});
t('peekOp は常に ok:false', () => {
  const p = peekOp();
  assert.equal(p.ok, false);
  assert.ok(p.title && p.reason);
});
t('makeQuiz は固定 seed で再現でき、正解で correct:true', () => {
  for (const seed of [1, 7, 42, 2026]) {
    const a = makeQuiz(lcg(seed));
    const b = makeQuiz(lcg(seed));
    assert.deepEqual(a, b);
    assert.equal(a.length, 6);
    const kinds = a.map((q) => q.type);
    const nc = kinds.filter((k) => k === 'count').length;
    assert.ok(nc >= 2 && nc <= 3);
    assert.equal(kinds.filter((k) => k === 'choice').length, 1);
    for (const q of a) {
      const ans = q.type === 'count' ? { ...q.answer } : q.correct;
      const r = checkAnswer(q, ans);
      assert.equal(r.correct, true, q.type);
      assert.ok(r.explain.length > 0);
      if (q.type === 'count') {
        assert.equal(checkAnswer(q, { size: q.answer.size + 1, ones: q.answer.ones }).correct, false);
        assert.deepEqual(q.answer, { size: size(q.after), ones: ones(q.after) });
      } else {
        const wrong = q.type === 'choice' ? (q.correct + 1) % q.options.length : !q.correct;
        assert.equal(checkAnswer(q, wrong).correct, false);
      }
    }
  }
  assert.notDeepEqual(makeQuiz(lcg(1)), makeQuiz(lcg(2)));
});
t('count の答えがばらける', () => {
  const seen = new Set();
  for (let s = 1; s <= 30; s++) makeQuiz(lcg(s)).filter((q) => q.type === 'count').forEach((q) => seen.add(`${q.answer.size}/${q.answer.ones}`));
  assert.ok(seen.size >= 6, [...seen].join(' '));
});
console.log(`\n${n} 件すべて通過`);
