// 別キャラの案。構図は案B(3頭身・腕組み)で固定し、髪型・服・色・小物だけを変える。
// 色は pal(素材名→5色)で差し替える。素材名は dot_engine.js の RAMPS を見る。
(function () {
  const { Pix, E, R, TRAP, SEG } = DotEngine, G = DotGirl.parts;

  const CHARS = {
    sera: { name: '黒髪ロング・セーラー服', note: 'いまの娘。基準', hair: 'long', outfit: 'sailor', pal: {} },
    hood: { name: '銀髪ボブ・パーカー', note: '眠そうなダウナー系。袖が長くて手が出ない', hair: 'bob', outfit: 'hood', pal: {
      hair: ['#ffffff', '#dcdff0', '#aeb4d0', '#8288ac', '#3c4060'],
      iris: ['#ffc2dc', '#ea6aa0', '#aa4276', '#6e2a50', '#3a1228'],
      uni:  ['#e4e0f6', '#bcb6dc', '#928bbc', '#686294', '#2e2a4e'],
      skirt:['#d2cdee', '#a8a1d0', '#8079ae', '#58528a', '#262244'] } },
    iin:  { name: '茶髪ツインテ・眼鏡・ブレザー', note: '委員長。眼鏡の奥のジト目', hair: 'twin', outfit: 'blazer', glasses: true, pal: {
      hair: ['#c99878', '#94604a', '#6e4438', '#4c2e29', '#261411'],
      iris: ['#c4efb4', '#72c46c', '#45934c', '#2b6035', '#143019'],
      uni:  ['#b86a7c', '#8a3a50', '#662a3e', '#461c2c', '#220d16'],
      skirt:['#8d92a6', '#686d84', '#4c5068', '#363a4e', '#1a1c28'],
      ribbon:['#ffe9a0', '#ecbc50', '#b48832', '#78591f', '#3a290c'] } },
    miko: { name: '黒髪ポニーテール・巫女', note: 'ゲートの番人。鳥居の門番という筋が通る', hair: 'pony', outfit: 'miko', pal: {
      iris: ['#ffe9aa', '#ebb44e', '#aa7e2c', '#6e4e1a', '#38250a'] } },
  };

  function build(P, f, ch) {
    const cx = 32, fy = 84, top = 3, hw = 24, hr = 12, o = ch.outfit;
    G.room(P, fy); P.ground(cx, fy - 1, 16, 3);
    G.backHair(P, cx, top, hw, { long: 54, bob: 33, twin: 31, pony: 34 }[ch.hair]);
    if (ch.hair === 'pony') { P.part('hair', SEG(cx + hr + 1, top + 7, cx + hr + 4, top + 38, 6.5), { L: [1, .2], sh: .5 }); P.part('ribbon', R(cx + hr - 1, top + 5, 3, 3), {}); }
    if (o === 'miko') G.legs(P, cx, 57, 80, 76, 4, 4, 4); else G.legs(P, cx, 57, 80, 69, 4, 4, 4);
    const sleeve = o === 'miko' ? 'white' : 'uni', wide = o === 'hood' || o === 'miko';
    if (o === 'sailor' || o === 'blazer') { G.skirt(P, cx, 44, 58, 16, 28); G.torso(P, cx, 29, 46, 20, 14, 7, o === 'blazer' ? { tie: true } : {}); }
    if (o === 'hood') {
      const h = P.part('uni', TRAP(cx, 29, 57, 22, 26), { L: [1, .25], sh: .6 });
      for (let x = 0; x < P.W; x++) if (h.has(56 * P.W + x)) P.put(x, 56, 'uni', 2);
      P.part('uni', R(cx - 6, 46, 12, 5), { flat: 1, tone: 2 });
      P.cast(h, 0, 2, ['skin', 'white'], 2);
      P.part('skirt', E(cx, 30, 9.5, 3.6), { L: [0, 1], sh: .3 });
      P.part('white', R(cx - 3, 32, 1, 7), { flat: 1 }); P.part('white', R(cx + 2, 32, 1, 6), { flat: 1, tone: 2 });
    }
    if (o === 'miko') {
      G.skirt(P, cx, 46, 77, 18, 30, 'ribbon');
      G.torso(P, cx, 29, 47, 20, 15, 7, { mat: 'white', collar: 'white', bow: false });
      P.part('ribbon', R(cx - 8, 44, 16, 3), { L: [0, 1], sh: .3 });
    }
    const th = wide ? 4 : 3, up = a => P.part(sleeve, SEG(cx + a, 31, cx + a, 41, th), { L: [1, 0], sh: .4 });
    up(-9.5); up(9.5);
    const fm = wide ? sleeve : 'skin';
    P.part(fm, SEG(cx + 8.5, 42.5, cx - 6.5, 39.5, th), { L: [0, 1], sh: .4, hi: -9 });
    const fa = P.part(fm, SEG(cx - 8.5, 40.5, cx + 6.5, 37.5, th), { L: [0, 1], sh: .4, hi: -9 });
    P.cast(fa, 1, 1, ['skin', 'uni', 'white'], 2);
    G.neck(P, cx, 25, 5, 4);
    if (ch.hair === 'twin') for (const s of [-1, 1]) {
      P.part('hair', SEG(cx + s * (hr + 1.5), top + 10, cx + s * (hr + 3.5), top + 40, 6), { L: [1, .2], sh: .5 });
      P.part('ribbon', R(cx + s * (hr + 1.5) - 2, top + 8, 4, 3), {});
    }
    G.head(P, cx, top, hw, f);
    if (ch.glasses) {   // 眼鏡。目(eyeY=15)の外側に枠だけ描く
      const ey = top + 12;
      for (const [x0, x1] of [[cx - 8, cx - 2], [cx + 1, cx + 7]]) {
        for (let x = x0; x <= x1; x++) { P.put(x, ey - 1, 'line'); P.put(x, ey + 5, 'line'); }
        for (let y = ey - 1; y <= ey + 5; y++) { P.put(x0, y, 'line'); P.put(x1, y, 'line'); }
      }
      P.put(cx - 1, ey, 'line'); P.put(cx, ey, 'line'); P.put(cx - 9, ey, 'line'); P.put(cx + 8, ey, 'line');
      P.put(cx - 6, ey + 4, 'white', 0); P.put(cx + 3, ey + 4, 'white', 0);
    }
    P.drop(5, 2);
  }
  function make(key, shade, ol, face) {
    const ch = CHARS[key], P = new Pix(64, 92, shade, ol, ch.pal);
    build(P, face, ch); P.outline(); return P;
  }
  globalThis.DotChars = { CHARS, make };
})();
