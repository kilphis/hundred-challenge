// dotp_char.js — 女の子を描く仕組み。数値は dotp_defs.js。描く順 = 奥から手前。
function drawGirl(hairKey, outfitKey, faceKey) {
  const { ellipse, capsule, poly, rect, or, and, minus, mirror, mirrorPts, fuzzy, ramp, fill, stroke, stamp, finish, hash } = DP;
  const s = DP.sprite(64, 114), G = GEO;
  const HR = HAIRS[hairKey], O = OUTFITS[outfitKey], F = FACES[faceKey];
  const skin = ramp(SKIN), hair = ramp(HR.base), blue = ramp(HR.inner);
  const top = ramp(O.top), rib = ramp(O.rib), tee = ramp(0xf4f6fa), pants = ramp(O.pants), shoe = ramp(O.shoes), sole = ramp(0xf2f4f8);
  const LR = f => [f, mirror(f)];                 // 左右ぶんの形
  const LRp = pts => [pts, mirrorPts(pts)];       // 左右ぶんの線
  const fleece = O.pat === 'fleece';
  const wob = f => (fleece ? fuzzy(f, 1.0) : f);  // フリースは縁をふわふわに

  // 1. 影
  fill(s, ellipse(32, 111, 22, 2.4), ramp(0xcfd8e6), { flat: true, ol: false });

  // 2. 靴(ズボンの裾の下に隠れる)
  const sh = G.shoeL;
  const shoeShape = capsule(sh.heel, sh.toe, sh.r0, sh.r1);
  LR(shoeShape).forEach((f, k) => {
    const id = fill(s, f, shoe, { tex: (px, py) => (py >= sh.soleY ? sole[1] : null) });
    stroke(s, id, k ? mirrorPts([[24.5, 104.6], [26.4, 105.8]]) : [[24.5, 104.6], [26.4, 105.8]], [255, 255, 255], 0.5);
  });

  // 3. ズボン
  let pantsL = 0;
  LR(poly(G.legL)).forEach((f, k) => {
    const id = fill(s, f, pants); if (!k) pantsL = id;
    G.pantsFolds.forEach(p => stroke(s, id, k ? mirrorPts(p) : p, 2));
  });

  // 4. 中に着ている白いシャツ(裾がのぞく)
  fill(s, poly(G.tee), tee);

  // 5. 後ろ髪(毛先の下側がインナーブルー)
  const hb = G.hairBack;
  fill(s, or(ellipse(hb.cx, hb.cy, hb.rx, hb.ry), poly(hb.skirt)), hair, {
    th: [0.7, -0.3],
    tex: (px, py, t) => (py > hb.innerY + hb.innerAmp * Math.abs(Math.sin(px * 0.9)) && Math.abs(px + 0.5 - 32) > 9.5 ? blue[t] : null),
  });

  // 6. 首(あごの下は影)
  fill(s, capsule(G.neck.a, G.neck.b, G.neck.r), skin, { tex: (px, py) => (py < 33 ? 2 : null) });

  // 7. 上着の胴
  const pat = (px, py, t) => {
    if (O.pat === 'plaid') {
      const gx = px % 7, gy = py % 7;
      if (gx === 0 || gy === 0) return PD[t];
      if (gx === 3 || gy === 3) return PL[t];
    }
    if (fleece) { const h = hash(px, py); return t === 1 && h < 0.17 ? 0 : t === 1 && h > 0.88 ? 2 : null; }
    return null;
  };
  const PD = O.dark && ramp(O.dark), PL = O.light && ramp(O.light);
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
  G.bodyFolds.forEach(p => LRp(p).forEach(q => stroke(s, torso, q, 2)));
  if (O.neck === 'v') { stroke(s, torso, [[25.5, 37], [32, 58]], 2); stroke(s, torso, [[38.5, 37], [32, 58]], 2); stroke(s, torso, [[32, 58], [32, 73]], 2);
    [62, 67.5, 72].forEach(y => fill(s, ellipse(31.2, y - 1, 1.2, 1.2), ramp(0x8b6a4a), { flat: true }));
    [[[20.5, 62], [26.5, 62], [26.5, 69], [20.5, 69], [20.5, 62]], [[37.5, 62], [43.5, 62], [43.5, 69], [37.5, 69], [37.5, 62]]].forEach(p => stroke(s, torso, p, 2, 0.5)); }
  if (O.neck === 'open') { stroke(s, torso, [[29.4, 38], [27.6, 73]], 2); stroke(s, torso, [[34.6, 38], [36.4, 73]], 2); }
  if (fleece) { stroke(s, torso, [[32, 38], [32, 73]], 2, 0.5); fill(s, rect(31, 39, 33, 41.5), ramp(0xc8d0dc), { flat: true, ol: false }); }

  // 8. えり元
  if (O.neck === 'crew') {
    fill(s, ellipse(32, 35, 8, 3.4), rib);
    fill(s, ellipse(32, 35.4, 5.6, 2.3), tee, { flat: true });
    fill(s, ellipse(32, 34.6, 5.2, 2.0), skin, { flat: true, ol: false });
  } else if (O.neck === 'zip') {
    fill(s, wob(ellipse(32, 35, 9.6, 4.6)), top, { tex: pat });
    fill(s, ellipse(32, 34.4, 4.6, 2.0), skin, { flat: true, ol: false });
  } else {
    fill(s, ellipse(32, 36, 6, 2.6), tee, { flat: true });
    fill(s, ellipse(32, 35.2, 4.3, 1.8), skin, { flat: true, ol: false });
    if (O.neck === 'open') LR(poly([[24, 34], [30.6, 36.5], [28.6, 42], [22.6, 38]])).forEach(f => fill(s, f, top, { tex: pat, th: [0.9, -0.3] }));
  }

  // 9. ヘッドホン(首にかけて、胸のあたりに耳当てが来る)
  const ph = G.phone, shell = ramp(ph.shell), pad = ramp(ph.pad);
  [1, -1].forEach(sg => {
    const cx = sg > 0 ? ph.cx : 64 - ph.cx;
    fill(s, ellipse(cx, ph.cy, ph.rx, ph.ry), shell);
    fill(s, ellipse(cx + sg * ph.padDx, ph.cy + 0.3, ph.padRx, ph.padRy), pad, { th: [0.5, -0.4] });
  });

  // 10. 腕(右の手はたらす / 左はポケット)
  const arm = (a, k) => {
    const [p0, p1, p2] = a.pts, [r0, r1, r2] = a.r;
    const f = minus(or(capsule(p0, p1, r0, r1), capsule(p1, p2, r1, r2)), rect(0, 73.4, 64, 120));
    if (a.hand) fill(s, capsule(a.hand[0], a.hand[1], 2.6, 2.3), skin, { th: [0.9, -0.3] });
    const id = fill(s, wob(f), top, { tex: pat, th: [0.8, -0.8] });
    G.armFolds.forEach(p => stroke(s, id, k ? mirrorPts(p) : p, 2));
    const cuff = ellipse(a.cuff[0], a.cuff[1], 5.2, 2.3);
    if (O.pat !== 'fleece') fill(s, cuff, O.pat === 'plaid' ? PD : rib, { tex: O.pat === 'plaid' ? null : (px, py) => rib[px & 1 ? 1 : 2] });
    else fill(s, wob(cuff), top, { tex: pat });
  };
  arm(G.armL, 0);
  arm(G.armR, 1);
  // ポケットのふち + キーホルダーのひよこ
  stroke(s, pantsL, G.pocket, 2);
  const ck = G.chick;
  fill(s, capsule(ck.chain[0], ck.chain[1], 0.5), ramp(0x9aa4b8), { flat: true, ol: false });
  fill(s, ellipse(ck.x, ck.y, 3, 2.8), [[255, 255, 255], [255, 250, 232], [238, 226, 196], [170, 160, 175]], { th: [0.7, -0.3] });
  fill(s, rect(ck.x - 4, ck.y - 0.6, ck.x - 2.4, ck.y + 0.6), ramp(0xf2a03a), { flat: true, ol: false });
  fill(s, rect(ck.x - 1.4, ck.y - 1.2, ck.x - 0.4, ck.y - 0.2), ramp(0x2a2a3c), { flat: true, ol: false });

  // 11. 顔
  const fc = G.face;
  fill(s, or(ellipse(fc.cx, fc.cy, fc.rx, fc.ry), poly(fc.jaw)), skin, { th: [0.9, -0.9], tex: (px, py) => (py < 16.6 ? 2 : null) });
  LR(ellipse(24.6, 25.4, 2.8, 1.5)).forEach(f => fill(s, f, ramp(BLUSH), { flat: true, ol: false }));
  const eye = EYES[F.eye], leg = { '#': EYE.lid, i: EYE.iris, j: EYE.iris2, h: EYE.hl };
  const L = Object.fromEntries(Object.entries(leg).map(([k, v]) => [k, DP.hex2rgb(v)]));
  stamp(s, 23, eye.y, eye.rows, L, false);
  stamp(s, 64 - 23 - eye.rows[0].length, eye.y, eye.rows, L, true);
  const mo = MOUTHS[F.mouth];
  stamp(s, mo.x, mo.y, mo.rows, { m: DP.hex2rgb(MOUTH), d: DP.hex2rgb(MOUTH_IN), t: DP.hex2rgb(TONGUE) });
  stamp(s, 32, 25, ['n'], { n: skin[2] });

  // 12. 前髪・サイドの髪(毛先の一部がインナーブルー)・アホ毛
  const sl = G.sideLock;
  const lockTex = (px, py, t) => (py > sl.tipY + 1.2 * Math.abs(Math.sin(px * 1.3)) ? blue[t] : null);
  LR(or(capsule(sl.a, sl.b, sl.r0, sl.r1), capsule(sl.a2, sl.b2, sl.r20, sl.r21))).forEach(f => fill(s, f, hair, { tex: lockTex, th: [0.8, -0.3] }));
  const bg = fill(s, poly(G.bangs), hair, { th: [0.7, -0.3] });
  G.bangStrands.forEach(p => stroke(s, bg, p, 2));
  G.bangLights.forEach(p => stroke(s, bg, p, 0));
  G.ahoge.forEach(p => fill(s, capsule(p[0], p[1], 0.55), hair, { flat: true, ol: false }));

  return finish(s);
}
