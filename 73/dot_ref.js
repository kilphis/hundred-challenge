// 参照画像(Gemini の無気力系キャラ)をドット絵にした版。道具は dot_engine.js だけ。
// 記号: 黒髪ミディアムボブ+青いインナーカラー / 灰青の半目 / ほんのり頬 / 首にかけた白いヘッドホン / 青系のゆるい服。
// 数値(色・服・表情)は上の PAL / FACES / CHARS に集めてある。体の作りは下の build 群。
(function () {
  const { Pix, E, R, OR, SUB, TRAP, SEG } = DotEngine;

  const PAL = {   // [ハイライト, 地, 影, 濃い影, 輪郭] 参照画像のクリーム色の部屋・水彩のやわらかい色に寄せた
    skin:  ['#fff1e6', '#fbe0cf', '#eebfae', '#cf9486', '#7a4a4a'],
    hair:  ['#6c5d5e', '#3e3436', '#2c2427', '#1e181b', '#0e0a0c'],
    ribbon:['#a9c8ee', '#6f9bd2', '#4f78ac', '#36557e', '#1b2d46'],   // 髪の青いインナー
    iris:  ['#a8b4d4', '#657498', '#46557a', '#2d3656', '#151a2c'],
    eyew:  ['#ffffff', '#f7f3f3', '#ddd5de', '#b9afc3', '#5a5070'],
    blush: ['#fbc4c0', '#f4a9a8', '#e48f94', '#cc7680', '#8e4658'],
    gpost: ['#d4dcf6', '#a3b0de', '#7482b8', '#505c90', '#262d4c'],   // ヘッドホンのクッション
    shoe:  ['#d9c9ad', '#b8a083', '#8f7a60', '#665440', '#2e241a'],   // 茶(ボタン)・靴
    skirt: ['#5f7aa8', '#465f8c', '#364b72', '#273654', '#121a2c'],   // デニム
    wall:  ['#fbf4e4', '#f1e6cf', '#e2d4b8', '#c9b896', '#8a7a5c'],
    floor: ['#e0c298', '#c9a574', '#ad8859', '#876840', '#4a3520'],
  };
  const FACES = {   // v=目の開き(0〜1) gx=黒目の横ずれ brow=眉の下がり mouth: flat/small/down
    bo:    { name: 'ぼー',   v: .55, gx: 0, brow: 0, mouth: 'flat' },
    nemui: { name: '眠い',   v: .2,  gx: 0, brow: 0, mouth: 'small' },
    jito:  { name: 'ジト目', v: .4,  gx: 1, brow: 1, mouth: 'down' },
  };
  const CHARS = {
    cardigan: { name: 'A カーディガン', note: '水色のカーディガンに白Tシャツ。ポケットに手。いちばん参照画像の1枚目に近い', H: 92, pal: {
      uni: ['#d6e6f6', '#b3cdea', '#8eaed0', '#6985aa', '#36495f'] } },
    plaid: { name: 'B チェックシャツ', note: '青いチェックのシャツを羽織って白T。肩の力が抜けている。ポケットに手', H: 92, pal: {
      uni: ['#8fa8e0', '#6382c4', '#4562a0', '#304880', '#18284c'] } },
    sweater: { name: 'C セーター', note: '濃いめの青の大きいセーター。無地で、いちばんシルエットが単純。ポケットに手', H: 92, pal: {
      uni: ['#7ea0da', '#557dc0', '#3d619a', '#2a4672', '#13233f'] } },
    fleece: { name: 'D フリースで腕組み', note: 'もこもこの水色フリース。腕を組んで「通さない」寄り。ゲートの番人に向く', H: 92, pal: {
      uni: ['#dceafa', '#bcd3f0', '#96b3da', '#7291b8', '#384c63'] } },
  };

  // ── 顔と髪 ─────────────────────────────────────────
  const BANG = [9, 11, 8, 10, 12, 9, 7, 10];   // 前髪の長さ(そろえない。流した感じ)
  function head(P, cx, top, f) {
    const hw = 24, hr = 12, eyeY = top + 13, len = 22;
    P.part('hair', OR(E(cx, top + hr, hr + 1, hr), R(cx - hr - 1, top + hr, hw + 2, len - hr - 3), E(cx, top + len - 3, hr + 1, 3)), { L: [1, .3], sh: .5 });
    P.put(cx - 14, top + len - 2, 'hair'); P.put(cx + 13, top + len - 1, 'hair');                 // 毛先の外ハネ
    const face = P.part('skin', E(cx, top + .58 * hw, .38 * hw, .41 * hw), { flat: 1 });
    P.cast(face, 0, 2, ['skin', 'white', 'uni'], 2);
    const bangs = P.part('hair', OR(AND_(E(cx, top + hr, hr + 1, hr), (x, y) => y < top + BANG[Math.floor(x - cx + 13) % 8]),
      R(cx - 12, top + 10, 3, 12), R(cx + 9, top + 10, 3, 11)), { L: [1, .2], sh: .55 });          // 前髪+頬にかかるサイドの髪
    P.cast(bangs, 1, 1, ['skin'], 2);
    // 青いインナー: 左右の毛先の内側
    P.part('ribbon', R(cx - 11, top + 16, 2, 7), { flat: 1, tone: 1 }); P.part('ribbon', R(cx + 9, top + 16, 2, 6), { flat: 1, tone: 1 });
    // 目: 太いまぶた線 + 半分だけ見える灰青の黒目 + 小さな光
    for (const s of [-1, 1]) {
      const xs = s < 0 ? cx - 8 : cx + 3;
      if (f.v < .3) { P.put(xs, eyeY, 'line'); for (let i = 1; i <= 3; i++) P.put(xs + i, eyeY + 1, 'line'); P.put(xs + 4, eyeY, 'line'); }
      else {
        for (let i = 0; i < 5; i++) P.put(xs + i, eyeY, 'line');
        P.put(xs - (s < 0 ? 1 : -5), eyeY, 'line');                                              // 目尻をほんの少し跳ねさせる
        const ix = Math.min(xs + 3, xs + 1 + f.gx);
        const rows = f.v < .5 ? 1 : 2;
        for (let r = 1; r <= rows; r++) { P.put(xs, eyeY + r, 'eyew'); P.put(xs + 4, eyeY + r, 'eyew'); for (let k = 0; k < 2; k++) P.put(ix + k, eyeY + r, 'iris', 2); P.put(ix, eyeY + 1, 'iris', 1); }
        P.put(ix + 1, eyeY + 1, 'eyew', 0);                                                      // 光
      }
      for (let k = 0; k < 4; k++) P.put(xs + k + (s < 0 ? 0 : 1), eyeY - 3 + f.brow + (s < 0 ? (k >= 2 ? 0 : -1) * 0 : 0) - (k === 1 || k === 2 ? 1 : 0), 'hair', 2);   // 細い眉
      for (let k = 0; k < 2; k++) P.put(xs + 1 + k, eyeY + 4, 'blush', 2);                       // 頬
    }
    const my = eyeY + 7;
    if (f.mouth === 'small') { P.put(cx - 1, my, 'line'); P.put(cx, my + 1, 'blush', 3); }
    else if (f.mouth === 'down') { P.put(cx - 2, my + 1, 'line'); P.put(cx - 1, my, 'line'); P.put(cx, my, 'line'); P.put(cx + 1, my + 1, 'line'); }
    else { P.put(cx - 1, my, 'line'); P.put(cx, my, 'line'); }
    return { face, bangs };
  }
  const AND_ = (a, b) => (x, y) => a(x, y) && b(x, y);

  // ── 部屋 ───────────────────────────────────────────
  function room(P, fy) {
    P.part('wall', R(0, 0, P.W, fy - 3), { bg: 1, flat: 1 });
    for (let x = 0; x < P.W; x++) { P.put(x, fy - 11, 'wall', 3, 0); P.put(x, fy - 10, 'wall', 2, 0); }   // 腰壁の帯
    P.part('floor', R(0, fy - 3, P.W, P.H - fy + 3), { bg: 1, flat: 1 });
    for (let x = 0; x < P.W; x++) { P.put(x, fy - 3, 'floor', 0, 0); if (x % 14 === 6) for (let y = fy - 2; y < P.H; y++) P.put(x, y, 'floor', 2, 0); }
  }
  const sh = { L: [1, .15], sh: .4, hi: -9 };

  // ── 体の共通部分 ───────────────────────────────────
  const CX = 32, FY = 85;
  function legs(P) {
    for (const s of [-1, 1]) {
      const x0 = s < 0 ? CX - 8 : CX + 1;
      P.part('skirt', R(x0, 60, 7, 22), { L: [1, .1], sh: .5 });
      P.part('white', R(x0, 79, 7, 3), { flat: 1, tone: 1 });
      P.part('white', E(x0 + 3.5, 83, 4.6, 2.4), { L: [1, .4], sh: .5 });
    }
  }
  function headphones(P) {
    for (const s of [-1, 1]) {
      P.part('white', E(CX + s * 7.5, 38, 3.6, 4.6), { L: [1, .4], sh: .5 });
      P.part('gpost', E(CX + s * 7.5, 38.5, 2, 3), { L: [1, .4], sh: .5 });
      P.part('white', R(CX + s * 7.5 - (s < 0 ? 0 : 1), 31, 1, 6), { flat: 1, tone: 2 });                 // 首のバンドが上へ
    }
  }
  function front(P) { P.cast(P.part('skin', R(CX - 3, 28, 6, 5), { flat: 1 }), 0, 0, [], 2); }
  const speckle = (P, set, mod) => { for (const i of set) { const x = i % P.W, y = (i / P.W) | 0; if ((((x * 73856093) ^ (y * 19349663)) >>> 4) % mod === 0) P.put(x, y, 'uni', 0); } };

  // ── 4着 ───────────────────────────────────────────
  function cardigan(P, f) {
    room(P, FY); P.ground(CX, FY - 1, 15, 3); legs(P); front(P);
    P.part('white', TRAP(CX, 32, 66, 20, 24), { L: [1, .3], sh: .6 });                           // 白T
    const hole = (x, y) => y < 54 && Math.abs(x - CX) <= 6 - (y - 32) * .27;
    const body = P.part('uni', SUB(OR(TRAP(CX, 32, 68, 24, 28), E(CX - 11, 35, 4, 3.5), E(CX + 11, 35, 4, 3.5)), hole), { L: [1, .25], sh: .6 });
    for (let y = 33; y < 68; y++) P.put(CX, y, 'uni', 2);                                         // 前立て
    for (const y of [56, 60, 64]) P.put(CX, y, 'shoe', 3);                                        // ボタン
    for (const s of [-1, 1]) {
      P.part('uni', SEG(CX + s * 12.5, 34, CX + s * 12.5, 57, 6), { L: [1, 0], sh: .45 });        // 袖
      P.part('uni', R(CX + s * 12.5 - 3, 56, 6, 2), { flat: 1, tone: 2 });                        // 袖口のリブ
      P.part('uni', R(CX + s * 8 - 3, 52, 6, 7), { flat: 1, tone: 2 });                           // ポケット(手が入っている)
    }
    P.cast(body, 0, 2, ['skin', 'white'], 2); headphones(P); head(P, 30, 6, f); P.drop(5, 2);
  }
  function plaid(P, f) {
    room(P, FY); P.ground(CX, FY - 1, 15, 3); legs(P); front(P);
    P.part('white', TRAP(CX, 32, 68, 17, 20), { L: [1, .3], sh: .6 });                           // 白T
    const hole = (x, y) => y >= 33 && Math.abs(x - CX) <= 5;
    const body = P.part('uni', SUB(OR(TRAP(CX, 32, 69, 24, 29), E(CX - 11, 35, 4, 3.5), E(CX + 11, 35, 4, 3.5)), hole), { L: [1, .25], sh: .6 });
    const arms = [-1, 1].map(s => P.part('uni', SEG(CX + s * 13, 34, CX + s * 12.5, 58, 6), { L: [1, 0], sh: .45 }));
    for (const set of [body, ...arms]) for (const i of set) {                                    // チェック柄
      const x = i % P.W, y = (i / P.W) | 0;
      if (x % 6 === 0 && y % 6 === 0) P.put(x, y, 'uni', 3); else if (x % 6 === 0) P.put(x, y, 'uni', 0); else if (y % 6 === 0) P.put(x, y, 'uni', 2);
    }
    for (const s of [-1, 1]) P.part('uni', R(CX + s * 12.5 - 3, 57, 6, 2), { flat: 1, tone: 3 });
    P.cast(body, 0, 2, ['skin', 'white'], 2); headphones(P); head(P, 30, 6, f); P.drop(5, 2);
  }
  function sweater(P, f) {
    room(P, FY); P.ground(CX, FY - 1, 15, 3); legs(P); front(P);
    const body = P.part('uni', OR(TRAP(CX, 32, 68, 25, 30), E(CX - 11, 35, 4, 3.5), E(CX + 11, 35, 4, 3.5)), { L: [1, .25], sh: .6 });
    P.part('uni', E(CX, 32, 7, 2.5), { L: [0, 1], sh: .3 }); P.put(CX, 32, 'skin', 2);              // 丸首
    for (let x = CX - 12; x <= CX + 12; x++) { P.put(x, 67, 'uni', 3); P.put(x, 66, 'uni', 2); }      // すそのリブ
    for (const s of [-1, 1]) {
      P.part('uni', SEG(CX + s * 13, 34, CX + s * 11, 58, 6.5), { L: [1, 0], sh: .45 });
      P.part('uni', R(CX + s * 11 - 3, 57, 6, 2), { flat: 1, tone: 3 });
    }
    P.cast(body, 0, 2, ['skin'], 2); headphones(P); head(P, 30, 6, f); P.drop(5, 2);
  }
  function fleece(P, f) {
    room(P, FY); P.ground(CX, FY - 1, 15, 3); legs(P); front(P);
    P.part('white', TRAP(CX, 32, 62, 8, 9), { flat: 1, tone: 1 });
    const body = P.part('uni', OR(TRAP(CX, 32, 66, 26, 30), E(CX - 12, 35, 4.5, 4), E(CX + 12, 35, 4.5, 4)), { L: [1, .25], sh: .6 });
    P.part('uni', E(CX, 31.5, 8.5, 3.5), { L: [0, 1], sh: .5 });                                  // 立ち襟のもこもこ
    P.part('white', R(CX, 34, 1, 31), { flat: 1, tone: 2 });                                      // ファスナー
    for (const s of [-1, 1]) P.part('uni', SEG(CX + s * 13.5, 34, CX + s * 13, 47, 7), { L: [1, 0], sh: .45 });   // 上腕
    const fore = P.part('uni', OR(SEG(CX - 12, 47, CX + 12, 45, 6.5), SEG(CX - 12, 47, CX + 12, 45, 6.5)), { L: [0, 1], sh: .4 });   // 組んだ前腕
    P.part('uni', SEG(CX - 3, 51, CX + 3, 51, 2), { flat: 1, tone: 2 });                          // 腕の重なりの影
    speckle(P, body, 9); speckle(P, fore, 7);
    P.cast(fore, 0, 2, ['uni'], 2); headphones(P); head(P, 30, 6, f); P.drop(5, 2);
  }
  const BUILD = { cardigan, plaid, sweater, fleece };
  function make(key, shade, ol, face) {
    const c = CHARS[key], P = new Pix(64, c.H, shade, ol, Object.assign({}, PAL, c.pal));
    BUILD[key](P, face); P.outline(); return P;
  }
  globalThis.DotRef = { FACES, CHARS, make };
})();
