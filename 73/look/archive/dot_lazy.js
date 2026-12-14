// 無気力系の娘(ゼロから作り直した版)。前の dot_girl / dot_chars は使わない。使うのは dot_engine.js の道具だけ。
// 無気力の記号: 半目で光のない黒目 / 目の下のくま / ハの字の眉 / 寝癖 / 猫背 / 余った袖 / 靴下サンダル。
(function () {
  const { Pix, E, R, OR, AND, TRAP, SEG } = DotEngine;

  const PAL = {   // 共通の色。肌は血色を落として青白く、壁・床は暗めの部屋
    skin: ['#f8e9df', '#efd5c6', '#d9acaa', '#b6808e', '#6a3b4c'],
    iris: ['#aaa6c4', '#6a6788', '#4a4868', '#2e2c46', '#15132a'],
    eyew: ['#f4f0f4', '#e6e0ea', '#c9c0d6', '#a79db8', '#5a5070'],
    wall: ['#7a8e98', '#5f737f', '#4a5c6a', '#364554', '#1a2430'],
    floor: ['#ad9885', '#927d6b', '#786551', '#5a4a3a', '#2e241a'],
  };
  const FACES = {   // v=目の開き(0〜1) gx=黒目の横ずれ  mouth: flat/yawn/down
    bo:    { name: 'ぼー',   v: .5, gx: 0, brow: 0, mouth: 'flat' },
    nemui: { name: '眠い',   v: .2, gx: 0, brow: 0, mouth: 'yawn' },
    darui: { name: 'だるい', v: .5, gx: 1, brow: 1, mouth: 'down' },
  };
  const CHARS = {
    jersey: { name: 'ジャージ猫背', note: '袖の余った大きめジャージに靴下サンダル。肩を落として立つ。寝癖と、ぴょんと立つ髪', W: 64, H: 92, pal: {
      hair: ['#58747a', '#33474f', '#27363e', '#1b262c', '#0c1216'], uni: ['#4a6aa8', '#33508a', '#243c6c', '#182a50', '#0a1228'], skirt: ['#6a6a7c', '#4a4a5c', '#363646', '#26263a', '#12121e'] } },
    blanket: { name: '毛布かぶり', note: '毛布を頭からかぶって、顔だけ出して立つ。足先がのぞく。シルエットが丸い', W: 64, H: 92, pal: {
      hair: ['#8c6a78', '#62444f', '#4a3340', '#34232c', '#180f14'], skirt: ['#f0cf78', '#d8a94a', '#aa7c30', '#765320', '#3a280e'] } },
    seat: { name: '体育座り', note: 'ぶかぶかのセーターで膝を抱え、あごを膝に乗せる。立たない', W: 64, H: 72, pal: {
      hair: ['#fff0c8', '#e8cf94', '#c0a068', '#8c7448', '#443620'], uni: ['#a8d4c0', '#7ab8a2', '#5a9684', '#3e6e62', '#1c3a34'] } },
    onesie: { name: '着ぐるみパジャマ', note: '耳つきフードのもこもこパジャマ。尻尾つき。袖で手が出ない', W: 64, H: 92, pal: {
      hair: ['#f0c8d8', '#d9a0b8', '#b0788f', '#7c5066', '#3c2230'], uni: ['#fff6e0', '#f0e0bc', '#cdb88e', '#9c8a68', '#4a3f2c'] } },
  };

  // ── 顔と髪 ─────────────────────────────────────────
  const BANG = [8, 9, 7, 9, 10, 8, 9, 7];   // 前髪の長さ(わざとそろえない)
  function head(P, cx, top, f, o = {}) {
    const hw = 24, hr = 12, eyeY = top + 13, len = o.len || 15;
    P.part('hair', OR(E(cx, top + hr, hr + 1, hr), R(cx - hr - 1, top + hr, hw + 2, len - hr - 3), E(cx, top + len - 3, hr + 1, 3)), { L: [1, .3], sh: .5 });
    for (const [dx, dy] of o.flick || []) P.put(cx + dx, top + len + dy, 'hair');                 // 外ハネ
    const face = P.part('skin', E(cx, top + .58 * hw, .38 * hw, .41 * hw), { flat: 1 });
    P.cast(face, 0, 2, ['skin', 'white', 'uni', 'skirt'], 2);
    const bangs = P.part('hair', AND(E(cx, top + hr, hr + 1, hr), (x, y) => y < top + BANG[Math.floor(x - cx + 13) % 8]), { L: [1, .2], sh: .55 });
    P.cast(bangs, 1, 1, ['skin'], 2);
    for (const [dx, dy] of o.ahoge || [[2, -1], [3, -2], [4, -3], [5, -3], [6, -2]]) P.put(cx + dx, top + dy, 'hair');   // 寝癖のくせ毛
    // 目: まぶた(太い線)+半分だけ見える黒目。光(ハイライト)は入れない
    for (const s of [-1, 1]) {
      const xs = s < 0 ? cx - 7 : cx + 3;
      if (f.v < .3) { P.put(xs, eyeY, 'line'); P.put(xs + 1, eyeY + 1, 'line'); P.put(xs + 2, eyeY + 1, 'line'); P.put(xs + 3, eyeY, 'line'); }   // ほぼ閉じ
      else {
        for (let i = 0; i < 4; i++) P.put(xs + i, eyeY, 'line');
        const ix = xs + 1 + f.gx - (f.gx && s < 0 ? 0 : 0);
        for (let r = 1; r <= 2; r++) { P.put(xs, eyeY + r, 'eyew'); P.put(xs + 3, eyeY + r, 'eyew'); P.put(Math.min(xs + 2, ix), eyeY + r, 'iris', 3); P.put(Math.min(xs + 2, ix) + 1, eyeY + r, 'iris', 3); }
        P.put(xs, eyeY + 2, 'skin', 2); P.put(xs + 3, eyeY + 2, 'skin', 2);
      }
      for (let i = 0; i < 4; i++) P.put(xs + i, eyeY + 3 + (f.v < .3 ? 0 : 0), 'skin', 3);        // くま
      for (let k = 0; k < 4; k++) P.put(xs + k, eyeY - 3 + f.brow + ((s < 0 ? k >= 2 : k <= 1) ? -1 : 0), 'hair', 2);   // ハの字の眉
    }
    const my = eyeY + 7;
    if (f.mouth === 'yawn') { for (let i = -1; i <= 1; i++) P.put(cx + i, my, 'line'); P.put(cx - 1, my + 1, 'line'); P.put(cx + 1, my + 1, 'line'); P.put(cx, my + 1, 'blush', 3); }
    else if (f.mouth === 'down') { P.put(cx - 2, my + 1, 'line'); P.put(cx - 1, my, 'line'); P.put(cx, my, 'line'); P.put(cx + 1, my + 1, 'line'); }
    else { P.put(cx - 1, my, 'line'); P.put(cx, my, 'line'); }
    return { face, bangs };
  }

  // ── 部屋 ───────────────────────────────────────────
  function room(P, fy) {
    P.part('wall', R(0, 0, P.W, fy - 3), { bg: 1, flat: 1 });
    for (let x = 0; x < P.W; x++) { P.put(x, fy - 12, 'wall', 0, 0); for (let y = fy - 11; y < fy - 3; y++) P.put(x, y, 'wall', 2, 0); }
    P.part('floor', R(0, fy - 3, P.W, P.H - fy + 3), { bg: 1, flat: 1 });
    for (let x = 0; x < P.W; x++) { P.put(x, fy - 3, 'floor', 0, 0); if (x % 14 === 6) for (let y = fy - 2; y < P.H; y++) P.put(x, y, 'floor', 2, 0); }
  }
  const sh = { L: [1, .15], sh: .4, hi: -9 };

  // ── 4人 ───────────────────────────────────────────
  function jersey(P, f) {
    const cx = 32, fy = 85; room(P, fy); P.ground(cx, fy - 1, 15, 3);
    for (const s of [-1, 1]) {   // 脚: 素足→靴下→サンダル
      const x0 = s < 0 ? cx - 6 : cx + 2;
      P.part('skin', R(x0, 66, 4, 10), sh); P.part('white', R(x0, 76, 4, 6), sh); P.part('shoe', R(x0 - (s < 0 ? 1 : 0), 82, 5, 3), { L: [1, .5], sh: .4 });
    }
    for (const s of [-1, 1]) P.part('skirt', R(s < 0 ? cx - 9 : cx + 1, 58, 8, 11), { L: [1, .2], sh: .5 });   // ショートパンツ
    const body = P.part('uni', OR(TRAP(cx, 32, 60, 22, 27), E(cx - 10, 35, 4, 3.5), E(cx + 10, 35, 4, 3.5)), { L: [1, .25], sh: .6 });
    for (let x = 0; x < P.W; x++) { if (body.has(59 * P.W + x)) P.put(x, 59, 'uni', 2); }
    P.part('white', R(cx, 35, 1, 24), { flat: 1, tone: 2 });                                   // ファスナー
    P.part('white', E(cx, 33, 6, 2.5), { L: [0, 1] });                                         // 立ち襟
    for (const s of [-1, 1]) {   // 余った袖(手が出ない)+ 袖口 + サイドライン
      P.part('uni', SEG(cx + s * 12.5, 34, cx + s * 13.5, 61, 5.5), { L: [1, 0], sh: .45 });
      P.part('white', R(cx + s * 15 - (s < 0 ? 1 : 0), 38, 1, 20), { flat: 1, tone: s < 0 ? 1 : 2 });
    }
    P.cast(body, 0, 2, ['skin'], 2);
    head(P, 30, 8, f, { flick: [[-14, -1], [-15, -2], [13, 0], [14, -1]], len: 17 });   // 頭は少し前に出して低く
    P.drop(5, 2);
  }
  function blanket(P, f) {
    const cx = 32, fy = 85; room(P, fy); P.ground(cx, fy - 1, 17, 3);
    for (const s of [-1, 1]) P.part('skin', E(cx + s * 5, 83, 4, 2.2), { L: [1, .4], sh: .5, hi: -9 });   // 足先
    P.part('skirt', E(cx, 19, 15, 15), { L: [1, .3], sh: .55 });                                         // フード状に頭をおおう
    const b = P.part('skirt', OR(TRAP(cx, 34, 83, 25, 46), E(cx, 37, 12.5, 6)), { L: [1, .15], sh: .55 });
    for (const i of b) { const y = (i / P.W) | 0, x = i % P.W; if (y % 9 < 2 && y > 40) P.put(x, y, 'white', P.t[i]); }
    for (let x = 0; x < P.W; x++) if (b.has(82 * P.W + x)) P.put(x, 82, 'skirt', 2);
    const hd = head(P, cx, 6, f, { len: 15, ahoge: [] });
    P.part('skin', R(cx - 3, 45, 3, 3), sh); P.part('skin', R(cx + 1, 46, 3, 3), sh);                   // 毛布を押さえる手
    P.cast(b, 0, 0, [], 2);
    P.drop(5, 2);
  }
  function seat(P, f) {
    const cx = 32, fy = 62; room(P, fy); P.ground(cx, fy - 1, 18, 3);
    P.part('uni', TRAP(cx, 27, 52, 24, 28), { L: [1, .25], sh: .6 });
    for (const s of [-1, 1]) {
      P.part('skin', R(cx + s * 6 - 2.5, 43, 5, 14), sh);                                              // すね
      P.part('white', E(cx + s * 6, 59, 4.8, 3), { L: [1, .4], sh: .5 });                                // 靴下の足先
    }
    for (const s of [-1, 1]) P.part('skin', E(cx + s * 6.5, 37, 6.5, 6.5), { L: [1, .5], sh: .5, hi: -9 });   // 膝
    for (const s of [-1, 1]) P.part('uni', SEG(cx + s * 12, 31, cx + s * 11.5, 45, 5), { L: [1, 0], sh: .45 });
    const arm = P.part('uni', SEG(cx - 11.5, 48, cx + 9.5, 49.5, 5), { L: [0, 1], sh: .4 });          // すねを抱える腕
    P.cast(arm, 0, 2, ['skin', 'white'], 2);
    const hd = head(P, cx, 5, f, { len: 20, flick: [[-14, 0], [13, 1]], ahoge: [[-6, -1], [-7, -2], [-7, -3]] });
    P.cast(hd.face, 0, 3, ['skin'], 2);                                                                 // あごの影(膝)
    P.drop(5, 2);
  }
  function onesie(P, f) {
    const cx = 32, fy = 85; room(P, fy); P.ground(cx, fy - 1, 16, 3);
    P.part('uni', E(cx + 15, 67, 3.6, 5), { L: [1, .3], sh: .5 });                                      // 尻尾
    for (const s of [-1, 1]) { P.part('uni', R(cx + s * 4 - 3, 62, 6, 20), { L: [1, 0], sh: .4 }); P.part('white', E(cx + s * 4.5, 83, 4.6, 2.6), { L: [1, .4], sh: .5 }); }
    const b = P.part('uni', E(cx, 48, 15, 19), { L: [1, .3], sh: .55 });
    P.part('white', E(cx, 53, 8, 9), { L: [1, .3], sh: .6 });                                           // おなかのパッチ
    for (const s of [-1, 1]) { P.part('uni', SEG(cx + s * 14, 36, cx + s * 15.5, 58, 7), { L: [1, 0], sh: .45 }); P.part('white', E(cx + s * 15.5, 60, 4.2, 3.6), { L: [1, .4], sh: .5 }); }
    P.part('uni', OR(E(cx - 8, 8, 3.4, 6), E(cx + 8, 8, 3.4, 6)), { L: [1, .3], sh: .5 });                // 耳
    P.part('blush', OR(E(cx - 8, 9, 1.5, 3.5), E(cx + 8, 9, 1.5, 3.5)), { flat: 1, tone: 2 });
    P.part('uni', E(cx, 20, 15, 15), { L: [1, .3], sh: .55 });                                          // フード
    P.cast(b, 0, 1, ['skin'], 2);
    head(P, cx, 7, f, { len: 12, ahoge: [] });
    P.drop(5, 2);
  }
  const BUILD = { jersey, blanket, seat, onesie };
  function make(key, shade, ol, face) {
    const c = CHARS[key], P = new Pix(c.W, c.H, shade, ol, Object.assign({}, PAL, c.pal));
    BUILD[key](P, face); P.outline(); return P;
  }
  globalThis.DotLazy = { FACES, CHARS, make };
})();
