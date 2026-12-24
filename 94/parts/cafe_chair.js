// 曲げ木のカフェチェア(1=1cm・原点=足元中心・底面 y=0・正面 +Z)
// 座面の縁の上端 45cm / 全高 85cm / 座面幅 40cm。曲げ木(濃い茶)・籐の編み座・脚先の金具。
window.MODELS = window.MODELS || {};
window.MODELS.cafe_chair = function () {
  const g = new THREE.Group();

  // ---- 乱数(毎回同じ見た目) ----
  let seed = 20261204;
  const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };

  // ---- 木の質感(grain が canvas の縦方向。horizontal=true なら横方向) ----
  function makeWood(horizontal) {
    const S = 512;
    const c = document.createElement('canvas'); c.width = c.height = S;
    const x = c.getContext('2d');
    if (horizontal) { x.translate(S, 0); x.rotate(Math.PI / 2); }
    // 地色(濃い茶)に縦のムラ
    x.fillStyle = '#4a2b17'; x.fillRect(0, 0, S, S);
    for (let i = 0; i < 40; i++) {
      const px = rnd() * S, w = 8 + rnd() * 40;
      const a = 0.05 + rnd() * 0.10;
      x.fillStyle = rnd() < 0.5 ? 'rgba(20,10,4,' + a + ')' : 'rgba(120,72,36,' + a + ')';
      x.fillRect(px, 0, w, S);
    }
    // 年輪の線(ゆるく波打つ)
    for (let i = 0; i < 210; i++) {
      const px = rnd() * S, amp = 1 + rnd() * 5, fr = 0.004 + rnd() * 0.01, ph = rnd() * 6.28;
      const dark = rnd() < 0.62;
      x.strokeStyle = dark ? 'rgba(22,11,5,' + (0.18 + rnd() * 0.35) + ')'
                           : 'rgba(150,96,52,' + (0.10 + rnd() * 0.2) + ')';
      x.lineWidth = 0.5 + rnd() * 1.6;
      x.beginPath();
      for (let y = 0; y <= S; y += 8) {
        const xx = px + Math.sin(y * fr * 6.28 + ph) * amp;
        if (y === 0) x.moveTo(xx, y); else x.lineTo(xx, y);
      }
      x.stroke();
    }
    // 節
    for (let i = 0; i < 3; i++) {
      const kx = rnd() * S, ky = rnd() * S;
      for (let r = 14; r > 2; r -= 3) {
        x.strokeStyle = 'rgba(18,8,3,' + (0.25 + (14 - r) * 0.03) + ')'; x.lineWidth = 1.4;
        x.beginPath(); x.ellipse(kx, ky, r * 0.6, r * 1.5, 0, 0, 6.28); x.stroke();
      }
    }
    // 使い込みの擦れ(明るい細い傷・手垢のムラ)
    for (let i = 0; i < 26; i++) {
      x.strokeStyle = 'rgba(190,130,80,' + (0.08 + rnd() * 0.15) + ')'; x.lineWidth = 0.7;
      const sx = rnd() * S, sy = rnd() * S;
      x.beginPath(); x.moveTo(sx, sy); x.lineTo(sx + (rnd() - 0.5) * 6, sy + 10 + rnd() * 40); x.stroke();
    }
    const t = new THREE.CanvasTexture(c);
    t.wrapS = t.wrapT = THREE.RepeatWrapping;
    return t;
  }
  const woodMatH = new THREE.MeshStandardMaterial({ map: makeWood(true), color: 0xffffff, roughness: 0.5, metalness: 0.0 });
  const woodMatV = new THREE.MeshStandardMaterial({ map: makeWood(false), color: 0xffffff, roughness: 0.5, metalness: 0.0 });

  // ---- 籐の編み座(丸い座面の上面) ----
  function makeCane() {
    const S = 512, P = 14;
    const c = document.createElement('canvas'); c.width = c.height = S;
    const x = c.getContext('2d');
    x.fillStyle = '#24160a'; x.fillRect(0, 0, S, S); // 穴・影
    function band(horiz, pos) {
      const tone = 150 + Math.floor(rnd() * 28);
      const col = 'rgb(' + (tone + 40) + ',' + (tone + 5) + ',' + (tone - 55) + ')';
      const w = 5;
      x.fillStyle = col;
      if (horiz) x.fillRect(0, pos - w / 2, S, w); else x.fillRect(pos - w / 2, 0, w, S);
      x.fillStyle = 'rgba(255,230,160,0.35)';
      if (horiz) x.fillRect(0, pos - 1.4, S, 1); else x.fillRect(pos - 1.4, 0, 1, S);
      x.fillStyle = 'rgba(40,22,8,0.45)';
      if (horiz) x.fillRect(0, pos + w / 2 - 1, S, 1); else x.fillRect(pos + w / 2 - 1, 0, 1, S);
    }
    for (let k = 0; k * P < S + P; k++) band(true, k * P);
    for (let k = 0; k * P < S + P; k++) band(false, k * P);
    // 斜めの籐: 交点にかかる短い線で穴を八角形にする
    x.lineCap = 'round';
    for (let i = 0; i * P < S + P; i++) {
      for (let j = 0; j * P < S + P; j++) {
        const px = i * P, py = j * P, L = P * 0.55;
        x.strokeStyle = 'rgba(176,134,70,0.95)'; x.lineWidth = 3.2;
        x.beginPath(); x.moveTo(px - L * 0.5, py - L * 0.5); x.lineTo(px + L * 0.5, py + L * 0.5);
        x.moveTo(px + L * 0.5, py - L * 0.5); x.lineTo(px - L * 0.5, py + L * 0.5); x.stroke();
        x.strokeStyle = 'rgba(235,200,130,0.55)'; x.lineWidth = 1;
        x.beginPath(); x.moveTo(px - L * 0.4, py - L * 0.5); x.lineTo(px + L * 0.4, py + L * 0.3);
        x.moveTo(px + L * 0.4, py - L * 0.5); x.lineTo(px - L * 0.4, py + L * 0.3); x.stroke();
      }
    }
    // 穴の暗さを足す(八角形の中心)
    for (let i = 0; i * P < S + P; i++) for (let j = 0; j * P < S + P; j++) {
      x.fillStyle = 'rgba(20,10,3,0.55)';
      x.beginPath(); x.arc(i * P + P / 2, j * P + P / 2, 2.6, 0, 6.28); x.fill();
    }
    // 使い込みの濃淡: 中央が飴色に、縁が明るい褪せ
    const gr = x.createRadialGradient(S / 2, S / 2, S * 0.12, S / 2, S / 2, S * 0.5);
    gr.addColorStop(0, 'rgba(110,60,15,0.30)'); gr.addColorStop(0.6, 'rgba(110,60,15,0.08)'); gr.addColorStop(1, 'rgba(255,240,200,0.10)');
    x.fillStyle = gr; x.fillRect(0, 0, S, S);
    for (let i = 0; i < 14; i++) {
      x.fillStyle = 'rgba(70,40,15,' + (0.05 + rnd() * 0.08) + ')';
      x.beginPath(); x.ellipse(rnd() * S, rnd() * S, 12 + rnd() * 34, 8 + rnd() * 24, rnd() * 3, 0, 6.28); x.fill();
    }
    const t = new THREE.CanvasTexture(c);
    t.wrapS = t.wrapT = THREE.RepeatWrapping;
    return t;
  }
  const caneTop = new THREE.MeshStandardMaterial({ map: makeCane(), color: 0xffffff, roughness: 0.82, metalness: 0.0 });
  const caneSide = new THREE.MeshStandardMaterial({ color: 0x8a5e2c, roughness: 0.85 });
  const caneBind = new THREE.MeshStandardMaterial({ color: 0x9a6c34, roughness: 0.8 });
  const metalMat = new THREE.MeshStandardMaterial({ color: 0xd9d5c8, metalness: 0.6, roughness: 0.35 });
  const rubberMat = new THREE.MeshStandardMaterial({ color: 0x242220, roughness: 0.9 });

  function add(mesh) { mesh.castShadow = true; mesh.receiveShadow = true; g.add(mesh); return mesh; }
  const V = (x, y, z) => new THREE.Vector3(x, y, z);

  function tube(pts, r, closed, seg) {
    const curve = new THREE.CatmullRomCurve3(pts, !!closed, 'catmullrom', 0.5);
    return add(new THREE.Mesh(new THREE.TubeGeometry(curve, seg || 60, r, 10, !!closed), woodMatH));
  }

  // ---- 座面: 木の縁 + 籐の編み ----
  const SEAT_Y = 43.5;          // 縁の中心(上端 45)
  const ringR = 18.5, ringT = 1.5;
  const ring = new THREE.Mesh(new THREE.TorusGeometry(ringR, ringT, 12, 72), woodMatH);
  ring.rotation.x = Math.PI / 2; ring.position.y = SEAT_Y; add(ring);
  // 籐の座(縁の内側に、すこし沈める)
  const cane = new THREE.Mesh(new THREE.CylinderGeometry(18.4, 18.4, 1.0, 72, 1),
    [caneSide, caneTop, caneSide]);
  cane.position.y = 43.9; add(cane);
  const bind = new THREE.Mesh(new THREE.TorusGeometry(18.0, 0.55, 8, 72), caneBind);
  bind.rotation.x = Math.PI / 2; bind.position.y = 44.35; add(bind);

  // ---- 後脚 + 背(S 字の一本の曲げ木) ----
  const rearPts = [
    [16.07, 2.6, -19.15], [15.2, 10, -18.1], [13.8, 22, -16.5], [11.4, 43, -13.5],
    [11.3, 50, -14.4], [11.0, 58, -16.0], [10.7, 66, -17.0], [10.5, 75, -16.6], [10.2, 82, -14.8]
  ];
  const rearCurves = [];
  [1, -1].forEach(s => {
    const pts = rearPts.map(p => V(p[0] * s, p[1], p[2]));
    const t = tube(pts, 1.4, false, 90);
    rearCurves.push(new THREE.CatmullRomCurve3(pts, false, 'catmullrom', 0.5));
  });
  const rc = rearCurves[0], rsamp = rc.getPoints(600);
  function postAt(y) {
    let best = rsamp[0], bd = 1e9;
    rsamp.forEach(p => { const d = Math.abs(p.y - y); if (d < bd) { bd = d; best = p; } });
    return best;
  }
  // 背の曲面上の点(x, y)の z: 後ろにふくらむ弧
  function backZ(x, y) {
    const p = postAt(y);
    const k = Math.max(0, 1 - (x / p.x) * (x / p.x));
    return p.z - 3.2 * k;
  }

  // 上の横桟(中央がやや高い弧)と中の横桟
  function railPts(y0, arch, n) {
    const p = postAt(y0), pts = [];
    for (let i = 0; i <= n; i++) {
      const x = -p.x + (2 * p.x) * (i / n);
      const k = Math.max(0, 1 - (x / p.x) * (x / p.x));
      pts.push(V(x, y0 + arch * k, p.z - 3.2 * k));
    }
    return pts;
  }
  const topRail = railPts(82.0, 1.4, 8);
  tube(topRail, 1.6, false, 60);   // 上の桟
  // 管の口をふさぐ丸い栓(桟の端・後柱の先)
  [topRail[0], topRail[topRail.length - 1]].forEach(q => {
    add(new THREE.Mesh(new THREE.SphereGeometry(1.6, 12, 8), woodMatH)).position.copy(q);
  });
  rearCurves.forEach(cv => {
    const e = cv.getPoint(1);
    add(new THREE.Mesh(new THREE.SphereGeometry(1.4, 12, 8), woodMatH)).position.copy(e);
  });
  tube(railPts(62.0, 0.0, 8), 1.2, false, 60);   // 中の桟
  // 背の中のわっか(縦長の楕円)
  const loopPts = [];
  for (let i = 0; i < 20; i++) {
    const t = (i / 20) * Math.PI * 2;
    const x = 5.2 * Math.sin(t), y = 72.0 + 9.5 * Math.cos(t);
    loopPts.push(V(x, y, backZ(x, y)));
  }
  tube(loopPts, 0.9, true, 64);

  // ---- 前脚(ろくろ挽きの先細り) ----
  const frontTop = [11.25, 43.0, 13.4], frontBot = [14.1, 2.6, 16.85];
  function lathe(a, b) {
    const A = V(a[0], a[1], a[2]), B = V(b[0], b[1], b[2]);
    const L = A.distanceTo(B);
    const prof = [];
    const rb = 1.25, rt = 1.7;
    const n = 14;
    for (let i = 0; i <= n; i++) {
      const u = i / n;
      let r = rb + (rt - rb) * u;
      const d = Math.abs(u - 0.36); if (d < 0.05) r += 0.4 * (1 - d / 0.05);   // ひと玉の輪
      const d2 = Math.abs(u - 0.9); if (d2 < 0.04) r += 0.25 * (1 - d2 / 0.04);
      prof.push(new THREE.Vector2(r, u * L));
    }
    const m = new THREE.Mesh(new THREE.LatheGeometry(prof, 16), woodMatV);
    m.position.copy(A);
    m.quaternion.setFromUnitVectors(V(0, 1, 0), B.clone().sub(A).normalize());
    return add(m);
  }
  [1, -1].forEach(s => lathe([frontBot[0] * s, frontBot[1], frontBot[2]], [frontTop[0] * s, frontTop[1], frontTop[2]]));

  // ---- 脚先の金具とゴム ----
  const feet = [[14.1, 16.85], [-14.1, 16.85], [16.07, -19.15], [-16.07, -19.15]];
  feet.forEach(f => {
    const fer = new THREE.Mesh(new THREE.CylinderGeometry(1.5, 1.6, 2.2, 16), metalMat);
    fer.position.set(f[0], 0.4 + 1.1, f[1]); add(fer);
    const cap = new THREE.Mesh(new THREE.CylinderGeometry(1.35, 1.4, 0.4, 16), rubberMat);
    cap.position.set(f[0], 0.2, f[1]); add(cap);
  });

  // ---- 脚をつなぐ下の輪(y=20) ----
  const rp = postAt(20);
  const sp = [
    V(0, 20, 20.3), V(12.9, 20, 15.4), V(20.0, 20, 0), V(rp.x, 20, rp.z),
    V(0, 20, -21.5), V(-rp.x, 20, rp.z), V(-20.0, 20, 0), V(-12.9, 20, 15.4)
  ];
  tube(sp, 0.9, true, 80);

  // ---- 当たり判定(ざっくり) ----
  g.userData.colliders = [
    [-20, 0, -26, 20, 45, 22],      // 座と脚まわり
    [-12, 45, -21, 12, 85, -11]     // 背
  ];
  return g;
};
