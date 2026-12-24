// コーヒーセット(白磁のカップ・ソーサー・金属スプーン・角砂糖2個)
// 1 = 1cm / 原点 = ソーサー底の中心(y=0) / +Z が正面 / 取っ手は +X(右)
window.MODELS = window.MODELS || {};
window.MODELS.coffee_set = function () {
  const group = new THREE.Group();
  group.name = 'coffee_set';

  // ---------- 共通 ----------
  function rnd(seed) { let s = seed; return function () { s = (s * 16807) % 2147483647; return (s - 1) / 2147483646; }; }
  function canvas(w, h) { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; }
  function tex(c) { const t = new THREE.CanvasTexture(c); t.anisotropy = 4; return t; }
  function shade(m) { m.castShadow = true; m.receiveShadow = true; return m; }
  const V2 = (x, y) => new THREE.Vector2(x, y);

  // 磁器のテクスチャ: lathe の v(=点の番号/(n-1))に合わせて帯を塗る
  function porcelainTexture(pts, paint, seed) {
    const W = 512, H = 512, c = canvas(W, H), g = c.getContext('2d'), r = rnd(seed);
    g.fillStyle = '#f8f6f1'; g.fillRect(0, 0, W, H);
    for (let i = 0; i < 900; i++) { // 釉のうっすらしたムラ
      g.fillStyle = 'rgba(' + (r() < 0.5 ? '235,232,224' : '255,255,252') + ',' + (0.15 + r() * 0.2) + ')';
      g.beginPath(); g.arc(r() * W, r() * H, 2 + r() * 10, 0, Math.PI * 2); g.fill();
    }
    const n = pts.length;
    const rowOf = (j) => (1 - j / (n - 1)) * H; // flipY: v=0 が下
    paint(g, rowOf, W, H, r);
    return tex(c);
  }
  function band(g, rowOf, W, j0, j1, color) {
    const y0 = rowOf(j1), y1 = rowOf(j0);
    g.fillStyle = color; g.fillRect(0, y0, W, y1 - y0);
  }
  // 小さな青い花(4弁)と葉のガーランド
  function garland(g, W, yc, size, count, r) {
    g.strokeStyle = 'rgba(40,70,140,0.75)'; g.lineWidth = 1.2;
    g.beginPath();
    for (let x = 0; x <= W; x += 4) {
      const y = yc + Math.sin(x / W * Math.PI * 2 * count) * size * 0.45;
      if (x === 0) g.moveTo(x, y); else g.lineTo(x, y);
    }
    g.stroke();
    for (let k = 0; k < count; k++) {
      const x = (k + 0.25) / count * W, y = yc - size * 0.45;
      g.fillStyle = 'rgba(36,66,150,0.85)';
      for (let p = 0; p < 4; p++) {
        const a = p * Math.PI / 2 + 0.4;
        g.beginPath(); g.ellipse(x + Math.cos(a) * size * 0.32, y + Math.sin(a) * size * 0.32, size * 0.28, size * 0.17, a, 0, Math.PI * 2); g.fill();
      }
      g.fillStyle = 'rgba(210,170,70,0.9)';
      g.beginPath(); g.arc(x, y, size * 0.12, 0, Math.PI * 2); g.fill();
      const x2 = (k + 0.75) / count * W, y2 = yc + size * 0.45; // 葉
      g.fillStyle = 'rgba(50,90,150,0.7)';
      g.beginPath(); g.ellipse(x2 - size * 0.2, y2, size * 0.26, size * 0.1, -0.5, 0, Math.PI * 2); g.fill();
      g.beginPath(); g.ellipse(x2 + size * 0.2, y2, size * 0.26, size * 0.1, 0.5, 0, Math.PI * 2); g.fill();
    }
  }

  function porcelainMat(map) {
    return new THREE.MeshPhysicalMaterial({
      color: 0xffffff, map: map, roughness: 0.2, metalness: 0.0, emissive: 0x1e1d1a,
      clearcoat: 1.0, clearcoatRoughness: 0.08
    });
  }
  const goldMat = new THREE.MeshStandardMaterial({ color: 0xf0c868, metalness: 0.65, roughness: 0.3, emissive: 0x2a1c00 });

  // ---------- ソーサー(径 14.1cm) ----------
  // 下面(中心→外) → 縁 → 上面(外→中心) の順。順に回すと法線が外向きになる
  const sTop = [ // 上面(r, y) 外 → 内
    [6.88, 1.70], [6.70, 1.60], [6.40, 1.36], [5.80, 1.08], [5.00, 0.86], [4.00, 0.71], [3.55, 0.67],
    [3.40, 0.61], [3.20, 0.54], [0.00, 0.54]
  ];
  const sPts = [
    V2(0.0, 0.24), V2(3.8, 0.24), V2(4.0, 0.05), V2(4.15, 0.0), V2(4.45, 0.0), V2(4.6, 0.08),
    V2(5.5, 0.42), V2(6.3, 0.78), V2(6.8, 1.13), V2(7.0, 1.38), V2(7.06, 1.55), V2(7.0, 1.66)
  ];
  const sTopStart = sPts.length;
  sTop.forEach(p => sPts.push(V2(p[0], p[1])));
  const saucerTex = porcelainTexture(sPts, function (g, rowOf, W, H, r) {
    band(g, rowOf, W, 2, 5, '#e6dccb');                  // 釉なしの高台(素地)
    band(g, rowOf, W, sTopStart + 6, sTopStart + 8, '#e8eef3'); // くぼみの縁に溜まった釉(青み)
    const y = (rowOf(sTopStart + 3) + rowOf(sTopStart + 4)) / 2; // r 5〜5.8 の平らな帯
    garland(g, W, y, 13, 18, r);
  }, 11);
  const saucer = shade(new THREE.Mesh(new THREE.LatheGeometry(sPts, 72), porcelainMat(saucerTex)));
  saucer.name = 'saucer';
  group.add(saucer);
  const sRim = shade(new THREE.Mesh(new THREE.TorusGeometry(6.93, 0.045, 6, 96), goldMat));
  sRim.rotation.x = Math.PI / 2; sRim.position.y = 1.70;
  group.add(sRim);

  // ソーサー上面の高さ(r → y)
  function surfY(rr) {
    for (let i = 0; i < sTop.length - 1; i++) {
      const a = sTop[i], b = sTop[i + 1];
      if (rr <= a[0] && rr >= b[0]) { const t = (rr - b[0]) / (a[0] - b[0]); return b[1] + (a[1] - b[1]) * t; }
    }
    return rr > sTop[0][0] ? sTop[0][1] : sTop[sTop.length - 1][1];
  }

  // ---------- カップ(口径 8.9cm・高さ 6.65cm) ----------
  const cup = new THREE.Group();
  cup.position.y = 0.54; // ソーサーのくぼみの底
  group.add(cup);
  const cPts = [
    V2(0.0, 0.12), V2(2.0, 0.12), V2(2.2, 0.0), V2(2.45, 0.04), V2(2.52, 0.38), // 高台
    V2(2.75, 0.62), V2(3.35, 1.4), V2(3.75, 2.2), V2(3.95, 2.9), V2(4.07, 3.6),
    V2(4.15, 4.2), V2(4.2, 4.8), V2(4.25, 5.4), V2(4.3, 6.0), V2(4.38, 6.38), // 外へ少し開く
    V2(4.45, 6.58), V2(4.43, 6.65), V2(4.36, 6.62),                            // 薄い縁
    V2(4.24, 6.4), V2(4.12, 5.9), V2(4.04, 5.3), V2(3.9, 4.2), V2(3.62, 2.9),
    V2(3.1, 1.6), V2(2.3, 0.82), V2(0.0, 0.62)
  ];
  const cupTex = porcelainTexture(cPts, function (g, rowOf, W, H, r) {
    band(g, rowOf, W, 1, 4, '#e6dccb'); // 高台の素地
    g.fillStyle = 'rgba(40,70,140,0.8)';
    g.fillRect(0, rowOf(10) - 1, W, 2.2);  // 細い青線 y=4.2
    g.fillRect(0, rowOf(12) - 1, W, 2.2);  // y=5.4
    garland(g, W, (rowOf(10) + rowOf(12)) / 2, 11, 12, r);
    band(g, rowOf, W, 22, 25, '#eef1f2'); // 内側の底(釉溜まり)
  }, 23);
  const cupBody = shade(new THREE.Mesh(new THREE.LatheGeometry(cPts, 72), porcelainMat(cupTex)));
  cupBody.name = 'cup';
  cup.add(cupBody);
  const cRim = shade(new THREE.Mesh(new THREE.TorusGeometry(4.43, 0.04, 6, 96), goldMat));
  cRim.rotation.x = Math.PI / 2; cRim.position.y = 6.645;
  cup.add(cRim);

  // 取っ手(+X 側。断面は前後に少しつぶした楕円)
  const hCurve = new THREE.CatmullRomCurve3([
    new THREE.Vector3(3.95, 5.75, 0), new THREE.Vector3(4.9, 6.05, 0), new THREE.Vector3(5.95, 5.75, 0),
    new THREE.Vector3(6.35, 4.75, 0), new THREE.Vector3(6.0, 3.55, 0), new THREE.Vector3(5.0, 2.7, 0),
    new THREE.Vector3(3.55, 2.35, 0)
  ]);
  const handle = shade(new THREE.Mesh(new THREE.TubeGeometry(hCurve, 48, 0.34, 12, false), porcelainMat(null)));
  handle.scale.z = 0.72;
  handle.name = 'handle';
  cup.add(handle);

  // コーヒーの面(クレマ+ハートのラテアート)
  function coffeeTexture() {
    const S = 512, c = canvas(S, S), g = c.getContext('2d'), r = rnd(7), cx = S / 2, cy = S / 2, R = S / 2;
    g.fillStyle = '#7a4520'; g.fillRect(0, 0, S, S);
    const gr = g.createRadialGradient(cx, cy, 0, cx, cy, R);
    gr.addColorStop(0, '#5a3015'); gr.addColorStop(0.7, '#6e3d1b'); gr.addColorStop(0.9, '#9a6232'); gr.addColorStop(1, '#b07a45');
    g.fillStyle = gr; g.fillRect(0, 0, S, S);
    for (let i = 0; i < 700; i++) { // クレマの泡
      const a = r() * Math.PI * 2, d = R * Math.sqrt(r());
      g.fillStyle = 'rgba(' + (r() < 0.5 ? '190,140,85' : '70,35,12') + ',' + (0.12 + r() * 0.2) + ')';
      g.beginPath(); g.arc(cx + Math.cos(a) * d, cy + Math.sin(a) * d, 1 + r() * 3, 0, Math.PI * 2); g.fill();
    }
    function heartPath(s, oy) { // 中心(cx, cy+oy)、上に二つの山、下に尖り
      const x = cx, y = cy + oy;
      g.beginPath();
      g.moveTo(x, y - 0.35 * s);
      g.bezierCurveTo(x - 0.15 * s, y - 0.85 * s, x - 1.0 * s, y - 0.75 * s, x - 0.95 * s, y - 0.15 * s);
      g.bezierCurveTo(x - 0.9 * s, y + 0.35 * s, x - 0.35 * s, y + 0.6 * s, x, y + 0.95 * s);
      g.bezierCurveTo(x + 0.35 * s, y + 0.6 * s, x + 0.9 * s, y + 0.35 * s, x + 0.95 * s, y - 0.15 * s);
      g.bezierCurveTo(x + 1.0 * s, y - 0.75 * s, x + 0.15 * s, y - 0.85 * s, x, y - 0.35 * s);
      g.closePath();
    }
    g.filter = 'blur(2px)';
    heartPath(140, -10); g.fillStyle = '#f2e4cc'; g.fill();
    // 重ねた層(薄茶の線)
    g.strokeStyle = 'rgba(176,122,70,0.75)'; g.lineWidth = 5;
    heartPath(105, 5); g.stroke();
    heartPath(72, 18); g.stroke();
    g.fillStyle = 'rgba(176,122,70,0.55)'; heartPath(38, 30); g.fill();
    // 注ぎ終わりの線(上から尖りまで)
    g.strokeStyle = 'rgba(150,95,50,0.8)'; g.lineWidth = 4;
    g.beginPath(); g.moveTo(cx, cy - 150); g.lineTo(cx, cy + 125); g.stroke();
    g.filter = 'none';
    return tex(c);
  }
  const coffee = shade(new THREE.Mesh(new THREE.CircleGeometry(4.1, 64),
    new THREE.MeshStandardMaterial({ map: coffeeTexture(), roughness: 0.22, metalness: 0.0 })));
  coffee.rotation.x = -Math.PI / 2;
  coffee.position.y = 5.65;
  coffee.name = 'coffee';
  cup.add(coffee);

  // ---------- スプーン(長さ 10.3cm、ソーサー手前に横向き) ----------
  const metal = new THREE.MeshStandardMaterial({ color: 0xf0f1f5, metalness: 0.55, roughness: 0.3, emissive: 0x18181c, side: THREE.DoubleSide });
  const spoon = new THREE.Group();
  const bowl = shade(new THREE.Mesh(new THREE.SphereGeometry(1, 28, 10, 0, Math.PI * 2, Math.PI / 2, Math.PI / 2), metal));
  bowl.scale.set(1.6, 0.42, 1.05);
  spoon.add(bowl);
  const hs = new THREE.Shape(); // 柄(x = 長さ方向, y = 幅)
  hs.moveTo(1.2, -0.28);
  hs.bezierCurveTo(2.2, -0.16, 3.5, -0.2, 5.0, -0.36);
  hs.bezierCurveTo(6.6, -0.55, 7.7, -0.6, 8.25, -0.3);
  hs.bezierCurveTo(8.55, -0.1, 8.55, 0.1, 8.25, 0.3);
  hs.bezierCurveTo(7.7, 0.6, 6.6, 0.55, 5.0, 0.36);
  hs.bezierCurveTo(3.5, 0.2, 2.2, 0.16, 1.2, 0.28);
  hs.closePath();
  const hGeo = new THREE.ExtrudeGeometry(hs, { depth: 0.1, bevelEnabled: true, bevelThickness: 0.03, bevelSize: 0.03, bevelSegments: 2, curveSegments: 16 });
  // 柄の平らな面に、映り込みの代わりの明暗の筋を描く(押し出しの UV は cm 単位)
  const sc = canvas(256, 32), sg = sc.getContext('2d'), sgr = sg.createLinearGradient(0, 0, 256, 0);
  [[0, '#8e9096'], [0.18, '#f4f5f8'], [0.32, '#b4b6bc'], [0.55, '#ffffff'], [0.7, '#9a9ca2'], [0.88, '#e8e9ee'], [1, '#a8aab0']]
    .forEach(a => sgr.addColorStop(a[0], a[1]));
  sg.fillStyle = sgr; sg.fillRect(0, 0, 256, 32);
  const sTex = tex(sc); sTex.repeat.set(1 / 8.6, 1); sTex.offset.set(-1.1 / 8.6, 0);
  const metalH = metal.clone(); metalH.map = sTex;
  const sHandle = shade(new THREE.Mesh(hGeo, metalH));
  sHandle.rotation.x = -Math.PI / 2; // 厚みを上向きに
  sHandle.position.y = -0.06;
  spoon.add(sHandle);
  // 置き場: 椀の中心 x=-3.2, z=4.85。椀の底がソーサー面に、柄の先が縁に乗る
  const bx = -3.2, bz = 4.85;
  const yBowl = surfY(Math.hypot(bx, bz)) + 0.44;
  const ex = bx + 8.5, yEnd = surfY(Math.min(6.88, Math.hypot(ex, bz))) + 0.09;
  spoon.position.set(bx, yBowl, bz);
  spoon.rotation.z = Math.atan2(yEnd - yBowl, 8.5);
  spoon.rotation.y = 0.04;
  spoon.name = 'spoon';
  group.add(spoon);

  // ---------- 角砂糖(1.5cm 角、2個) ----------
  function sugarTexture(seed) {
    const S = 128, c = canvas(S, S), g = c.getContext('2d'), r = rnd(seed);
    g.fillStyle = '#f6f4ee'; g.fillRect(0, 0, S, S);
    for (let i = 0; i < 1400; i++) {
      const v = 215 + Math.floor(r() * 40);
      g.fillStyle = 'rgba(' + v + ',' + v + ',' + (v - 6) + ',' + (0.4 + r() * 0.5) + ')';
      g.fillRect(r() * S, r() * S, 1 + r() * 2.5, 1 + r() * 2.5);
    }
    return tex(c);
  }
  const sugarMat = new THREE.MeshStandardMaterial({ map: sugarTexture(5), roughness: 0.9, metalness: 0.0, emissive: 0x1a1a18, bumpMap: sugarTexture(9), bumpScale: 0.03 });
  function cube() {
    const s = 1.5 - 0.12, sh = new THREE.Shape();
    sh.moveTo(-s / 2, -s / 2); sh.lineTo(s / 2, -s / 2); sh.lineTo(s / 2, s / 2); sh.lineTo(-s / 2, s / 2); sh.closePath();
    const geo = new THREE.ExtrudeGeometry(sh, { depth: s, bevelEnabled: true, bevelThickness: 0.06, bevelSize: 0.06, bevelSegments: 2 });
    geo.translate(0, 0, -s / 2);
    geo.rotateX(-Math.PI / 2);
    geo.translate(0, 0.06, 0); // 底を y=0 に
    // UV を 1.5cm で 0..1 に(押し出しの既定 UV は cm 単位)
    const uv = geo.attributes.uv;
    for (let i = 0; i < uv.count; i++) uv.setXY(i, uv.getX(i) / 1.5 + 0.5, uv.getY(i) / 1.5 + 0.5);
    return shade(new THREE.Mesh(geo, sugarMat));
  }
  function placeOnSaucer(m, x, z, yaw) {
    const rr = Math.hypot(x, z), d = 0.05;
    const slope = (surfY(rr + d) - surfY(rr - d)) / (2 * d);
    const n = new THREE.Vector3(-slope * x / rr, 1, -slope * z / rr).normalize();
    const q = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), n);
    const qy = new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 1, 0), yaw);
    m.quaternion.copy(q.multiply(qy));
    // 外側(高い側)の角が沈まないよう、中心の高さに傾き分を足す
    m.position.set(x, surfY(rr) + Math.abs(slope) * 0.75 * 0.9, z);
  }
  const sugar1 = cube(); placeOnSaucer(sugar1, -5.7, 0.6, 0.5); sugar1.name = 'sugar1'; group.add(sugar1);
  const sugar2 = cube(); placeOnSaucer(sugar2, -5.0, 2.45, -0.25); sugar2.name = 'sugar2'; group.add(sugar2);

  return group;
};
