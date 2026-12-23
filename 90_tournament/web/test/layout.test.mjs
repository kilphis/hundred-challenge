// node --test web/test/layout.test.mjs  (または web/ で node --test)
import test from "node:test";
import assert from "node:assert/strict";
import { layout, skeleton, sizeFor, nextMatchOf } from "../layout.js";
import { makeBracket, order } from "../mock_bracket.js";
import { D } from "../defs.js";

const EPS = 1e-9;
const pidsOf = (n) => Array.from({ length: n }, (_, i) => `p${i}`);
const rect = (p) => ({ x0: p.x - D.layout.card.w / 2, x1: p.x + D.layout.card.w / 2, y0: p.y - D.layout.card.h / 2, y1: p.y + D.layout.card.h / 2 });
const overlap = (a, b) => a.x0 < b.x1 - EPS && b.x0 < a.x1 - EPS && a.y0 < b.y1 - EPS && b.y0 < a.y1 - EPS;

test("標準シード順", () => {
  assert.deepEqual(order(8), [0, 7, 3, 4, 1, 6, 2, 5]);
  assert.deepEqual(order(2), [0, 1]);
});

for (const orient of ["ltr", "btt"]) {
  for (let n = 2; n <= 16; n++) {
    test(`${orient} N=${n}`, () => {
      const br = makeBracket(pidsOf(n), n * 7);
      const L = layout(br, orient);
      const size = sizeFor(n);
      const horiz = orient === "ltr";
      const cross = (p) => (horiz ? p.y : p.x), axis = (p) => (horiz ? p.x : p.y);

      assert.equal(L.size, size);
      assert.equal(L.leaves.length, size);
      assert.equal(L.nodes.length, size - 1);
      assert.equal(L.lines.length, 2 * (size - 1));

      // 葉は等間隔(横断方向)で、進行方向は同じ列
      for (let k = 1; k < size; k++) {
        assert.ok(Math.abs(cross(L.leaves[k]) - cross(L.leaves[k - 1]) - L.pitch) < EPS, "葉の間隔");
        assert.ok(Math.abs(axis(L.leaves[k]) - axis(L.leaves[0])) < EPS);
      }
      // 親は子の中点。進行方向は1列ずつ進む(btt は上へ = y が減る)
      const posOf = (kid) => (kid.type === "leaf" ? L.leaves[kid.k] : L.nodeById[kid.id]);
      for (const nd of L.nodes) {
        const [a, b] = nd.kids.map(posOf);
        assert.ok(Math.abs(cross(nd) - (cross(a) + cross(b)) / 2) < EPS, `${nd.id} は子の中点`);
        const step = axis(nd) - axis(a);
        assert.ok(Math.abs(Math.abs(step) - L.gap) < EPS, "列の間隔");
        assert.ok(horiz ? step > 0 : step < 0, "進む向き");
      }
      assert.ok(Math.abs(cross(L.champion) - cross(L.nodeById[`r${L.rounds - 1}m0`])) < EPS);

      // 札の四角が重ならない(葉・試合・優勝の枠すべて)
      const all = [...L.leaves, ...L.nodes, L.champion].map(rect);
      for (let i = 0; i < all.length; i++) for (let j = i + 1; j < all.length; j++) assert.ok(!overlap(all[i], all[j]), `重なり ${i} ${j}`);
      // 図の中に収まる
      for (const r of all) assert.ok(r.x0 >= 0 && r.y0 >= 0 && r.x1 <= L.width && r.y1 <= L.height, "はみ出し");

      // 線: 端点が子と親に一致し、パスは M で始まる
      for (const ln of L.lines) {
        const nd = L.nodeById[ln.matchId];
        assert.deepEqual({ x: ln.to.x, y: ln.to.y }, { x: nd.x, y: nd.y });
        assert.match(ln.d, /^M/);
      }

      // 不戦(bye): size-N 個。1試合に2つ入らない。相手側は不在でない
      const byes = L.leaves.filter((l) => l.bye);
      assert.equal(byes.length, size - n);
      for (const l of byes) assert.ok(!L.leaves[l.k ^ 1].bye, "同じ試合に不戦が2つ");
      const done = br.matches.filter((m) => m.reason === "bye");
      assert.equal(done.length, size - n);
      for (const m of done) assert.ok(L.nodeById[m.id].bye);

      // 向き: btt は葉が最下段で優勝が最上段
      if (!horiz) {
        assert.ok(L.leaves[0].y > L.nodes[0].y && L.nodes.at(-1).y > L.champion.y);
      } else {
        assert.ok(L.leaves[0].x < L.nodes[0].x && L.nodes.at(-1).x < L.champion.x);
      }
    });
  }
}

test("skeleton は makeBracket と同じ id・next", () => {
  for (const n of [2, 3, 5, 8, 11, 16]) {
    const a = skeleton(sizeFor(n)), b = makeBracket(pidsOf(n), 3);
    assert.deepEqual(a.matches.map((m) => [m.id, m.next]), b.matches.map((m) => [m.id, m.next]));
  }
});

test("nextMatchOf: 自分の未終了の最小ラウンド", () => {
  const br = makeBracket(pidsOf(6), 5);
  const first = br.matches.find((m) => m.state === "ready");
  const pid = first.a.pid;
  assert.equal(nextMatchOf(br, pid).id, first.id);
  assert.equal(nextMatchOf(br, "nobody"), null);
});
