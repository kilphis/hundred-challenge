// dotp_char.js — 女の子を描く仕組み。数値は dotp_defs.js(GEO / POSES / LEGS / SCENE)。描く順 = 奥から手前。
function drawGirl(hairKey, outfitKey, faceKey, poseKey = 'stand') {
  const { ellipse, capsule, poly, rect, or, minus, mirror, mirrorPts, fuzzy, ramp, fill, stroke, stamp, finish, hash, setTf } = DP;
  const s = DP.sprite(64, 114), G = GEO, P = POSES[poseKey], LG = LEGS[P.legs];
  const HR = HAIRS[hairKey], O = OUTFITS[outfitKey], F = FACES[faceKey];
  const skin = ramp(SKIN), hair = ramp(HR.base), blue = ramp(HR.inner);
  const top = ramp(O.top), rib = ramp(O.rib), tee = ramp(0xf4f6fa), pants = ramp(O.pants), shoe = ramp(O.shoes), sole = ramp(0xf2f4f8);
  const LR = f => [f, mirror(f)];
  const fleece = O.pat === 'fleece';
  const wob = f => (fleece ? fuzzy(f, 1.0) : f);
  // 変換: 地面(動かない) / 体(胴・腕) / 頭(体 + さらにずれ)
  const ground = () => setTf(s, { y0: 73 });
  const body = () => setTf(s, { ...P.up, y0: 73 });
  const head = () => setTf(s, { ox: P.up.ox + P.head.dx, oy: P.up.oy + P.head.dy, k: P.up.k, y0: 73 });

  // ===== 1. 地面: 影・背景・足 =====
  ground();
  fill(s, ellipse(32, 111, 22, 2.4), ramp(0xcfd8e6), { flat: true, ol: false });
  if (P.scene === 'wall') {
    const w = SCENE.wall, id = fill(s, rect(w.x, 0, 64, 112), ramp(w.col), { flat: true, ol: false });
    stroke(s, id, [[w.x + 0.5, 0], [w.x + 0.5, 111]], ramp(w.line)[1], 0.55);
  }
  if (P.scene === 'step') {
    const c = SCENE.step;
    fill(s, rect(c.x0, c.faceY, c.x1, 111), ramp(c.face), { flat: true });
    fill(s, rect(c.x0, c.topY, c.x1, c.faceY), ramp(c.top), { flat: true });
  }
  const drawShoe = ([heel, toe]) => {
    const id = fill(s, capsule(heel, toe, G.shoe.r0, G.shoe.r1), shoe, { tex: (px, py) => (py >= G.shoe.soleY ? sole[1] : null) });
    const d = Math.sign(toe[0] - heel[0]);
    stroke(s, id, [[heel[0] + d * 2.5, 104.8], [heel[0] + d * 4.4, 106]], [255, 255, 255], 0.5);
  };
  let pantsL = 0, pantsR = 0;
  const drawLegs = () => {
    ground();
  if (P.legs === 'sit') {
    drawShoe(LG.shoeL); drawShoe(LG.shoeL.map(([x, y]) => [64 - x, y]));
    [false, true].forEach(m => {
      const f = q => (m ? [64 - q[0], q[1]] : q);
      const id = fill(s, or(capsule(f(LG.shin[0]), f(LG.shin[1]), LG.sr[0], LG.sr[1]), capsule(f(LG.thigh[0]), f(LG.thigh[1]), LG.thr)), pants);
      const kn = fill(s, ellipse(m ? 64 - LG.knee[0] : LG.knee[0], LG.knee[1], LG.kr[0], LG.kr[1]), pants, { th: [0.5, -0.5] });
      stroke(s, kn, m ? mirrorPts([[23.5, 84], [28, 88]]) : [[23.5, 84], [28, 88]], 2);
      if (!m) pantsL = id;
    });
  } else {
    drawShoe(LG.shoeL); drawShoe(LG.shoeR);
    [LG.L, LG.R].forEach((pts, k) => {
      const id = fill(s, poly(pts), pants);
      G.pantsFolds.forEach(p => stroke(s, id, k ? mirrorPts(p) : p, 2));
      k ? (pantsR = id) : (pantsL = id);
    });
  }

  };
  if (P.legs !== 'sit') drawLegs();

  // ===== 2. 頭の奥: 後ろ髪・首 =====
  head();
  const hb = G.hairBack;
  fill(s, or(ellipse(hb.cx, hb.cy, hb.rx, hb.ry), poly(hb.skirt)), hair, {
    th: [0.7, -0.3],
    tex: (px, py, t) => (py > hb.innerY + hb.innerAmp * Math.abs(Math.sin(px * 0.9)) && Math.abs(px + 0.5 - 32) > hb.innerGap ? blue[t] : null),
  });
  fill(s, capsule(G.neck.a, G.neck.b, G.neck.r), skin, { tex: (px, py) => (py < 33 ? 2 : null) });

  // ===== 3. 体: シャツ・胴・えり・ヘッドホン・腕 =====
  body();
  fill(s, poly(G.tee), tee);
  const PD = O.dark && ramp(O.dark), PL = O.light && ramp(O.light);
  const pat = (px, py, t) => {
    if (O.pat === 'plaid') {
      const gx = px % 7, gy = py % 7;
      if (gx === 0 || gy === 0) return PD[t];
      if (gx === 3 || gy === 3) return PL[t];
    }
    if (fleece) { const h = hash(px, py); return t === 1 && h < 0.17 ? 0 : t === 1 && h > 0.88 ? 2 : null; }
    return null;
  };
  const inV = poly(G.vNeck);
  const inOpen = (x, y) => y >= 37 && Math.abs(x - 32) < 2.6 + (y - 37) * 0.05;
  const torsoTex = (px, py, t) => {
    const x = px + 0.5, y = py + 0.5;
    if (O.hem && y >= 69) return rib[px & 1 ? 1 : 2];
    if (O.neck === 'v' && inV(x, y)) return tee[t];
    if (O.neck === 'open' && inOpen(x, y)) return tee[t];
    return pat(px, py, t);
  };
  const torso = fill(s, wob(poly(G.torso)), top, { tex: torsoTex, th: [0.8, -0.8] });
  G.bodyFolds.forEach(p => [p, mirrorPts(p)].forEach(q => stroke(s, torso, q, 2)));
  if (O.neck === 'v') {
    stroke(s, torso, [[26, 37], [32, 58]], 2); stroke(s, torso, [[38, 37], [32, 58]], 2); stroke(s, torso, [[32, 58], [32, 73]], 2);
    [62, 67.5, 72].forEach(y => fill(s, ellipse(31.2, y - 1, 1.2, 1.2), ramp(0x8b6a4a), { flat: true }));
    [[[21.5, 62], [27, 62], [27, 69], [21.5, 69], [21.5, 62]], [[37, 62], [42.5, 62], [42.5, 69], [37, 69], [37, 62]]].forEach(p => stroke(s, torso, p, 2, 0.5));
  }
  if (O.neck === 'open') { stroke(s, torso, [[29.4, 38], [27.6, 73]], 2); stroke(s, torso, [[34.6, 38], [36.4, 73]], 2); }
  if (fleece) { stroke(s, torso, [[32, 38], [32, 73]], 2, 0.5); fill(s, rect(31, 39, 33, 41.5), ramp(0xc8d0dc), { flat: true, ol: false }); }

  if (O.neck === 'crew') {
    fill(s, ellipse(32, 35, 7.4, 3.2), rib);
    fill(s, ellipse(32, 35.4, 5.2, 2.2), tee, { flat: true });
    fill(s, ellipse(32, 34.6, 4.8, 1.9), skin, { flat: true, ol: false });
  } else if (O.neck === 'zip') {
    fill(s, wob(ellipse(32, 35, 9, 4.4)), top, { tex: pat });
    fill(s, ellipse(32, 34.4, 4.4, 1.9), skin, { flat: true, ol: false });
  } else {
    fill(s, ellipse(32, 36, 6, 2.6), tee, { flat: true });
    fill(s, ellipse(32, 35.2, 4.3, 1.8), skin, { flat: true, ol: false });
    if (O.neck === 'open') LR(poly([[24.5, 34], [30.6, 36.5], [28.8, 42], [23.2, 38]])).forEach(f => fill(s, f, top, { tex: pat, th: [0.9, -0.3] }));
  }

  const ph = G.phone, shell = ramp(ph.shell), pad = ramp(ph.pad);
  [1, -1].forEach(sg => {
    const cx = sg > 0 ? ph.cx : 64 - ph.cx;
    fill(s, ellipse(cx, ph.cy, ph.rx, ph.ry), shell);
    fill(s, ellipse(cx + sg * ph.padDx, ph.cy + 0.3, ph.padRx, ph.padRy), pad, { th: [0.5, -0.4] });
  });

  if (P.legs === 'sit') { drawLegs(); body(); }   // 膝は胴の手前
  const arm = (a, k) => {
    const [p0, p1, p2] = a.pts, [r0, r1, r2] = a.r;
    const f = minus(or(capsule(p0, p1, r0, r1), capsule(p1, p2, r1, r2)), rect(0, a.cuff[1] + 0.8, 64, 120));
    if (a.hand) fill(s, capsule(a.hand[0], a.hand[1], 2.5, 2.2), skin, { th: [0.9, -0.3] });
    const id = fill(s, wob(f), top, { tex: pat, th: [0.8, -0.8] });
    G.armFolds.forEach(p => stroke(s, id, k ? mirrorPts(p) : p, 2));
    const cuff = ellipse(a.cuff[0], a.cuff[1], 4.6, 2.2);
    if (fleece) fill(s, wob(cuff), top, { tex: pat });
    else fill(s, cuff, O.pat === 'plaid' ? PD : rib, { tex: O.pat === 'plaid' ? null : (px) => rib[px & 1 ? 1 : 2] });
  };
  arm(P.armL, 0); arm(P.armR, 1);

  // ===== 4. ポケットのふち・キーホルダー(ズボンの上) =====
  ground();
  if (P.armL.pocket) stroke(s, pantsL, G.pocket, 2);
  if (P.armR.pocket) stroke(s, pantsR, mirrorPts(G.pocket), 2);
  if (P.chick) {
    const ck = G.chick;
    fill(s, capsule(ck.chain[0], ck.chain[1], 0.5), ramp(0x9aa4b8), { flat: true, ol: false });
    fill(s, ellipse(ck.x, ck.y, 3, 2.8), [[255, 255, 255], [255, 250, 232], [238, 226, 196], [170, 160, 175]], { th: [0.7, -0.3] });
    fill(s, rect(ck.x - 4, ck.y - 0.6, ck.x - 2.4, ck.y + 0.6), ramp(0xf2a03a), { flat: true, ol: false });
    fill(s, rect(ck.x - 1.4, ck.y - 1.2, ck.x - 0.4, ck.y - 0.2), ramp(0x2a2a3c), { flat: true, ol: false });
  }

  // ===== 5. 頭: 顔・目・口・前髪・触覚 =====
  head();
  const fc = G.face;
  fill(s, or(ellipse(fc.cx, fc.cy, fc.rx, fc.ry), poly(fc.jaw)), skin, { th: [0.9, -0.9], tex: (px, py) => (py < 16.6 ? 2 : null) });
  LR(ellipse(24.6, 25.4, 2.8, 1.5)).forEach(f => fill(s, f, ramp(BLUSH), { flat: true, ol: false }));
  const eye = EYES[F.eye], L = Object.fromEntries(Object.entries({ '#': EYE.lid, i: EYE.iris, j: EYE.iris2, h: EYE.hl }).map(([k, v]) => [k, DP.hex2rgb(v)]));
  stamp(s, 23, eye.y, eye.rows, L, false);
  stamp(s, 64 - 23 - eye.rows[0].length, eye.y, eye.rows, L, true);
  const mo = MOUTHS[F.mouth];
  stamp(s, mo.x, mo.y, mo.rows, { m: DP.hex2rgb(MOUTH), d: DP.hex2rgb(MOUTH_IN), t: DP.hex2rgb(TONGUE) });
  stamp(s, 32, 25, ['n'], { n: skin[2] });

  const sl = G.sideLock;
  const lockTex = (px, py, t) => (py > sl.tipY + 1.2 * Math.abs(Math.sin(px * 1.3)) ? blue[t] : null);
  LR(or(capsule(sl.a, sl.b, sl.r0, sl.r1), capsule(sl.a2, sl.b2, sl.r20, sl.r21))).forEach(f => fill(s, f, hair, { tex: lockTex, th: [0.8, -0.3] }));
  LR(capsule(sl.flick[0], sl.flick[1], sl.fr[0], sl.fr[1])).forEach(f => fill(s, f, blue, { th: [0.8, -0.3] }));
  const bg = fill(s, poly(G.bangs), hair, { th: [0.7, -0.3] });
  G.bangStrands.forEach(p => stroke(s, bg, p, 2));
  G.bangLights.forEach(p => stroke(s, bg, p, 0));
  G.ahoge.forEach(p => fill(s, capsule(p[0], p[1], 0.55), hair, { flat: true, ol: false }));

  return finish(s);
}
