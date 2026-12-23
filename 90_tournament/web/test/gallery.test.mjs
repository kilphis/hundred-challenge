// node --test web/test/gallery.test.mjs  (または web/ で node --test)
import test from "node:test";
import assert from "node:assert/strict";
import { colsFor, gridFor } from "../gallery_grid.js";
import { audible } from "../audible.js";
import { D } from "../defs.js";

test("列数: スマホ縦は2列・広い画面は3〜4列", () => {
  assert.equal(colsFor(390), 2); assert.equal(colsFor(520), 2); assert.equal(colsFor(521), 3);
  assert.equal(colsFor(900), 3); assert.equal(colsFor(901), 4); assert.equal(colsFor(1900), 4);
});

for (const w of [320, 390, 500, 700, 1000, 1400, 1920]) {
  test(`格子が幅 ${w}px に収まる`, () => {
    const g = gridFor(w), gap = D.gallery.gap;
    assert.ok(g.tw * g.cols + gap * (g.cols - 1) <= w, "はみ出さない");
    assert.ok(w - (g.tw * g.cols + gap * (g.cols - 1)) < g.cols + 1, "余りは端数だけ");
    assert.ok(Math.abs(g.k - g.tw / D.gallery.design.w) < 1e-9);
    assert.ok(g.bh > 0 && Math.abs(g.bh - D.gallery.design.h * g.k) <= 0.5);
  });
}

test("8試合(16人の第1ラウンド)はスマホ幅で 4 行、広い画面で 2 行", () => {
  assert.equal(Math.ceil(8 / gridFor(390).cols), 4);
  assert.equal(Math.ceil(8 / gridFor(1400).cols), 2);
});

test("ギャラリー: 強調中の1枚だけ音が出る(観戦者・敗退者・大画面)", () => {
  const ids = Array.from({ length: 8 }, (_, i) => `r0m${i}`), focus = "r0m3";
  const heard = ids.filter((target) => audible({ target, mine: false, inMatch: false, viewing: focus }));
  assert.deepEqual(heard, [focus]);
});

test("ギャラリーを開けない人(自分の試合が進行中)は、強調に関係なく自分の試合だけ", () => {
  assert.equal(audible({ target: "r0m0", mine: true, inMatch: true, viewing: "r0m3" }), true);
  assert.equal(audible({ target: "r0m3", mine: false, inMatch: true, viewing: "r0m3" }), false);
});
