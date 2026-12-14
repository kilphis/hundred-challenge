// ゲートの娘のドット絵。顔・髪・体の部品を作って、4つの構図(A〜D)で組む。
// 数値は全部ここ。形を変えたいときは各 build の数字だけ触ればいい。
(function () {
  const { Pix, E, R, OR, AND, SUB, TRAP, SEG } = DotEngine;

  // 表情。v=目の開き(0〜1) t=目尻(+上がる/-下がる) gx=黒目の横ずれ  b.y=眉の高さ b.a=眉の内側(+上がる=困り/-下がる=怒り)
  const FACES = {
    stare: { name: 'じとー', L: { v: .6, t: 0, gx: 0 }, R: { v: .6, t: 0, gx: 0 }, bL: { y: 0, a: -1 }, bR: { y: 0, a: -1 }, mouth: 'flat', blush: 0 },
    sigh:  { name: '呆れ',   L: { v: .6, t: -1, gx: -1 }, R: { v: .6, t: -1, gx: -1 }, bL: { y: -1, a: 1 }, bR: { y: -1, a: 1 }, mouth: 'frown', blush: 1 },
    doubt: { name: '疑い',   L: { v: .7, t: 0, gx: 0 }, R: { v: .4, t: 1, gx: 0 }, bL: { y: -2, a: 0 }, bR: { y: 1, a: -1 }, mouth: 'side', blush: 0 },
  };

  // ── 頭 ───────────────────────────────────────────
  const scOf = hw => hw >= 30 ? 2 : hw >= 22 ? 1 : 0;   // 顔の大きさの段(目の大きさが変わる)

  function backHair(P, cx, top, hw, bottom) {
    const hr = hw / 2, cy = top + hr;
    P.part('hair', OR(E(cx, cy, hr, hr), R(cx - hr, cy, hw, bottom - 4 - cy), E(cx, bottom - 4, hr, 4)), { L: [1, .3], sh: .5 });
  }

  function features(P, cx, eyeY, sc, f) {
    const ew = [4, 5, 7][sc], gap = [2, 4, 4][sc], iw = [2, 2, 3][sc], maxVis = [3, 4, 5][sc];
    for (const side of [-1, 1]) {
      const e = side < 0 ? f.L : f.R, b = side < 0 ? f.bL : f.bR;
      const xs = side < 0 ? cx - gap / 2 - ew : cx + gap / 2, outer = side < 0 ? xs : xs + ew - 1;
      const vis = Math.max(1, Math.round(maxVis * e.v));
      for (let i = 0; i < ew; i++) P.put(xs + i, eyeY, 'line');                       // 上まぶた(まつ毛)
      if (e.t > 0) P.put(outer, eyeY - 1, 'line');                                     // 目尻が上がる
      const ix = Math.max(xs, Math.min(xs + ew - iw, xs + Math.floor((ew - iw) / 2) + e.gx));
      for (let r = 1; r <= vis; r++) {
        for (let i = 0; i < ew; i++) { if (r === vis && vis >= 3 && (i === 0 || i === ew - 1)) continue; P.put(xs + i, eyeY + r, 'eyew'); }
        for (let i = 0; i < iw; i++) P.put(ix + i, eyeY + r, 'iris', r === 1 ? 3 : r === vis && vis > 1 ? 2 : 1);   // 黒目の上はまぶたの影
      }
      if (e.t < 0) P.put(outer, eyeY + 1, 'line');                                     // 目尻が下がる
      if (sc >= 1 && vis >= 2) P.put(ix, eyeY + vis, 'eyew', 0);                       // ハイライト
      const by = eyeY - (sc === 2 ? 3 : 2) + b.y;
      for (let k = 0; k < ew; k++) {
        const inner = side < 0 ? k / (ew - 1) : 1 - k / (ew - 1);
        P.put(xs + k, by - Math.round(b.a * inner), 'hair', 2);
      }
      if (f.blush) for (let i = 1; i < ew - 1; i++) P.put(xs + i, eyeY + [3, 3, 4][sc], 'blush');
    }
    if (sc >= 1) P.put(cx, eyeY + maxVis - 1, 'skin', 2);                              // 鼻
    const my = eyeY + [4, 5, 6][sc], mw = [2, 4, 4][sc];
    for (let i = 0; i < mw; i++) {
      const edge = i === 0 || i === mw - 1;
      const dy = f.mouth === 'frown' ? (edge ? 1 : 0) : f.mouth === 'side' ? (i < mw / 2 ? 1 : 0) : 0;
      P.put(cx - mw / 2 + i, my + dy, 'line');
    }
  }

  function head(P, cx, top, hw, f) {
    const sc = scOf(hw), hr = hw / 2;
    const face = P.part('skin', E(cx, top + .55 * hw, .37 * hw, .43 * hw), { flat: 1 });
    P.cast(face, 0, sc ? 2 : 1, ['skin', 'white', 'uni'], 2);                           // あごの影(首・襟へ)
    const lw = Math.max(2, Math.round(.13 * hw)), ly0 = top + .30 * hw, ly1 = top + .88 * hw;
    const lock = s => P.part('hair', E(cx + s * (.47 * hw - lw / 2), (ly0 + ly1) / 2, lw / 2 + .3, (ly1 - ly0) / 2), { L: [1, 0], sh: .3 });
    const lockL = lock(-1), lockR = lock(1);
    const jag = sc === 2 ? [0, 1, 2, 1] : [0, 1, 1, 0], by = top + Math.round(.30 * hw);
    const bangs = P.part('hair', AND(E(cx, top + hr, hr, hr), (x, y) => y < by + jag[Math.floor(Math.abs(x - cx)) % 4]), { L: [1, .2], sh: .55 });
    P.cast(bangs, sc ? 1 : 0, sc === 2 ? 2 : 1, ['skin'], 2);                           // 前髪の影(おでこ)
    P.cast(lockL, 1, 0, ['skin'], 2);                                                   // 横髪の影(ほお)
    if (sc >= 1) for (let i = 0; i < Math.round(.22 * hw); i++) P.put(cx - Math.round(.30 * hw) + i, top + Math.round(.17 * hw) + (i < 2 ? 1 : 0), 'hair', 0);
    const rb = Math.round(hw / 12);                                                     // 髪のリボン
    P.part('ribbon', R(cx + Math.round(.30 * hw), top + Math.round(.14 * hw), rb + 1, rb + 1), {});
    features(P, cx, top + Math.round(.5 * hw), sc, f);
  }

  // ── 体の部品 ───────────────────────────────────────
  function legs(P, cx, y0, y1, sockY, lw, gap, shoeH) {
    for (const s of [-1, 1]) {
      const x0 = s < 0 ? cx - gap / 2 - lw : cx + gap / 2;
      P.part('skin', R(x0, y0, lw, sockY - y0), { L: [1, .1], sh: .4, hi: -9 });
      P.part('white', R(x0, sockY, lw, y1 - sockY), { L: [1, .1], sh: .4 });
      P.part('shoe', R(x0 - (s < 0 ? 1 : 0), y1, lw + 1, shoeH), { L: [1, .5], sh: .4 });
    }
  }
  function skirt(P, cx, y0, y1, w0, w1, mat = 'skirt') {
    const s = P.part(mat, TRAP(cx, y0, y1, w0, w1), { L: [1, .3], sh: .55 });
    for (let y = y0; y < y1; y++) for (let x = 0; x < P.W; x++) {
      if (!s.has(y * P.W + x)) continue;
      const u = x < cx ? cx - 1 - x : x - cx;
      if (u % 4 === 2 || y === y1 - 1) P.put(x, y, mat, 2);                               // ひだ・裾
    }
    P.cast(s, 0, 2, ['skin', 'white'], 2);                                              // スカートの影(脚)
    return s;
  }
  function torso(P, cx, y0, y1, w0, w1, cv, o = {}) {   // o: mat=上着の素材 collar=襟の素材 tie=ネクタイ bow=false で胸の飾りなし
    const mat = o.mat || 'uni', col = o.collar || 'white', body = TRAP(cx, y0, y1, w0, w1);
    P.part(mat, body, { L: [1, .25], sh: .6 });
    const hole = (x, y) => y >= y0 && y < y0 + cv && Math.abs(x - cx) <= (cv - 1 - (y - y0)) * .6 + 1;
    P.part(col, AND(AND(body, (x, y) => y < y0 + cv), (x, y) => !hole(x, y)), { L: [1, 0], sh: .6 });
    P.part('skin', AND(body, hole), { flat: 1, tone: 2 });
    if (o.bow === false) return;
    if (o.tie) { P.part('ribbon', R(cx - 1, y0 + cv - 2, 2, 2), {}); P.part('ribbon', R(cx - 1, y0 + cv, 2, 8), { L: [1, 0], sh: .3 }); return; }
    P.part('ribbon', R(cx - 2, y0 + cv - 2, 4, 3), {});
    P.part('ribbon', R(cx - 2, y0 + cv + 1, 1, 3), { flat: 1 }); P.part('ribbon', R(cx + 1, y0 + cv + 1, 1, 2), { flat: 1, tone: 2 });
  }
  function neck(P, cx, y0, h, w) { P.part('skin', R(cx - w / 2, y0, w, h), { flat: 1 }); }
  function armDown(P, cx, side, y0, len, off) {
    const x = cx + side * off, ym = y0 + len * .55;
    P.part('uni', SEG(x, y0, x, ym, 3), { L: [1, 0], sh: .4 });
    P.part('skin', SEG(x, ym, x, y0 + len, 3), { L: [1, 0], sh: .4, hi: -9 });
  }

  // ── 部屋・ゲート ───────────────────────────────────
  function room(P, floorY) {
    P.part('wall', R(0, 0, P.W, floorY - 3), { bg: 1, flat: 1 });
    for (let x = 0; x < P.W; x++) { P.put(x, floorY - 12, 'wall', 0, 0); for (let y = floorY - 11; y < floorY - 3; y++) P.put(x, y, 'wall', 2, 0); }
    P.part('floor', R(0, floorY - 3, P.W, P.H - floorY + 3), { bg: 1, flat: 1 });
    for (let x = 0; x < P.W; x++) { P.put(x, floorY - 3, 'floor', 0, 0); if (x % 16 === 8) for (let y = floorY - 2; y < P.H; y++) P.put(x, y, 'floor', 2, 0); }
  }
  function gate(P, floorY) {
    const post = x => { const s = P.part('gpost', R(x, 20, 7, floorY - 20), { bg: 1, L: [1, 0], sh: .4 }); P.part('gpost', R(x - 2, 16, 11, 5), { bg: 1, L: [0, 1], sh: .3 }); P.cast(s, 3, 1, ['wall'], 2); };
    post(6); post(P.W - 13);
    const bar = R(13, 60, P.W - 26, 6), st = (x, y) => ((Math.floor(x) + Math.floor(y)) >> 2) & 1;
    const a = P.part('gred', AND(bar, (x, y) => st(x, y) === 0), { bg: 1, L: [0, 1], sh: .35, hi: -.6 });
    const b = P.part('white', AND(bar, (x, y) => st(x, y) === 1), { bg: 1, L: [0, 1], sh: .35, hi: -.6 });
    P.cast(new Set([...a, ...b]), 1, 3, ['wall'], 2);
  }

  // ── 4つの構図 ──────────────────────────────────────
  function buildA(P, f) {   // 2頭身 ちび立ち
    const cx = 32, fy = 67; room(P, fy); P.ground(cx, fy - 1, 15, 3);
    backHair(P, cx, 2, 34, 52);
    legs(P, cx, 54, 64, 59, 4, 4, 3);
    skirt(P, cx, 46, 56, 18, 24);
    torso(P, cx, 36, 48, 16, 12, 6);
    armDown(P, cx, -1, 37, 11, 9.5); armDown(P, cx, 1, 37, 11, 9.5);
    neck(P, cx, 33, 5, 6);
    head(P, cx, 2, 34, f);
    P.drop(5, 2);
  }
  function buildB(P, f) {   // 3頭身 腕組み
    const cx = 32, fy = 84; room(P, fy); P.ground(cx, fy - 1, 16, 3);
    backHair(P, cx, 3, 24, 54);
    legs(P, cx, 57, 80, 69, 4, 4, 4);
    skirt(P, cx, 44, 58, 16, 28);
    torso(P, cx, 29, 46, 20, 14, 7);
    P.part('uni', SEG(cx - 9.5, 31, cx - 9.5, 41, 3), { L: [1, 0], sh: .4 }); P.part('uni', SEG(cx + 9.5, 31, cx + 9.5, 41, 3), { L: [1, 0], sh: .4 });
    const fb = P.part('skin', SEG(cx + 8.5, 42.5, cx - 6.5, 39.5, 3), { L: [0, 1], sh: .4, hi: -9 });   // 右腕(奥)
    const fa = P.part('skin', SEG(cx - 8.5, 40.5, cx + 6.5, 37.5, 3), { L: [0, 1], sh: .4, hi: -9 });   // 左腕(手前)
    P.cast(fa, 1, 1, ['skin', 'uni'], 2);
    neck(P, cx, 25, 5, 4);
    head(P, cx, 3, 24, f);
    P.drop(5, 2);
  }
  function buildC(P, f) {   // 5頭身 ゲート前・片手を腰
    const cx = 40, fy = 99; room(P, fy); gate(P, fy); P.ground(cx, fy - 1, 16, 3);
    backHair(P, cx, 4, 20, 56);
    legs(P, cx, 61, 95, 82, 4, 2, 4);
    skirt(P, cx, 44, 62, 13, 22);
    torso(P, cx, 26, 46, 16, 12, 5);
    P.part('uni', SEG(cx + 8.5, 28, cx + 8.5, 36, 3), { L: [1, 0], sh: .4 }); P.part('skin', SEG(cx + 8.5, 36, cx + 8.5, 46, 3), { L: [1, 0], sh: .4, hi: -9 });
    P.part('uni', SEG(cx - 8.5, 28, cx - 11.5, 36, 3), { L: [1, 0], sh: .4 });
    const fa = P.part('skin', SEG(cx - 11.5, 36, cx - 6.5, 45, 3), { L: [1, 0], sh: .4, hi: -9 });
    P.cast(fa, 1, 0, ['uni', 'skirt'], 2);
    neck(P, cx, 22, 5, 4);
    head(P, cx, 4, 20, f);
    P.drop(5, 2);
  }
  function buildD(P, f) {   // ノベル風: 全身 + 顔アップ窓 + セリフ枠
    const cx = 26, fy = 73; room(P, fy); P.ground(cx, fy - 1, 14, 3);
    backHair(P, cx, 4, 22, 50);
    legs(P, cx, 52, 70, 62, 4, 4, 3);
    skirt(P, cx, 41, 53, 14, 24);
    torso(P, cx, 26, 42, 18, 12, 6);
    armDown(P, cx, -1, 28, 14, 8.5); armDown(P, cx, 1, 28, 14, 8.5);
    neck(P, cx, 23, 5, 4);
    head(P, cx, 4, 22, f);
    P.drop(5, 2);
    // 顔アップ窓(窓の中だけに描く)
    P.clip = [54, 6, 92, 44];
    P.part('wall', R(54, 6, 38, 38), { bg: 1, flat: 1, tone: 0 });
    const pcx = 73; backHair(P, pcx, 6, 32, 70);
    P.part('uni', E(pcx, 56, 22, 17), { L: [1, .3], sh: .6 });
    P.part('white', AND(E(pcx, 56, 22, 17), (x, y) => y < 48 && Math.abs(x - pcx) >= (48 - y) * .5 + 3), { L: [1, 0] });
    P.part('ribbon', R(pcx - 3, 42, 6, 4), {});
    neck(P, pcx, 34, 8, 8);
    head(P, pcx, 6, 32, f);
    P.clip = null;
    P.outline();
    const box = (x0, y0, x1, y1, bgMat) => {
      for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) {
        const edge = x < x0 + 2 || x >= x1 - 2 || y < y0 + 2 || y >= y1 - 2;
        if (edge || bgMat) P.put(x, y, edge ? 'frame' : bgMat, edge ? (x === x0 || y === y0 ? 0 : x === x1 - 1 || y === y1 - 1 ? 3 : 1) : 1, 0);
      }
    };
    box(52, 4, 94, 46, null); box(52, 50, 94, 84, 'panel');
    [[57, 59, 30], [57, 66, 24], [57, 73, 14]].forEach(([x, y, n]) => { for (let i = 0; i < n; i++) if (i % 5 !== 4) { P.put(x + i, y, 'white', 1, 0); P.put(x + i, y + 1, 'white', 1, 0); } });
    for (let i = 0; i < 4; i++) for (let j = 0; j <= i; j++) P.put(86 + j, 78 + i, 'ribbon', 1, 0);
    P.ol = false;   // 窓は輪郭を二重にしない
  }

  const VARIANTS = {
    A: { W: 64, H: 72, build: buildA },
    B: { W: 64, H: 92, build: buildB },
    C: { W: 80, H: 112, build: buildC },
    D: { W: 96, H: 88, build: buildD },
  };
  function make(key, shade, ol, face) {
    const v = VARIANTS[key], P = new Pix(v.W, v.H, shade, ol);
    v.build(P, face);
    if (key !== 'D') P.outline();
    return P;
  }
  globalThis.DotGirl = { FACES, VARIANTS, make, parts: { backHair, head, legs, skirt, torso, neck, room } };
})();
