// 座っている猫(茶トラ・白い胸と靴下)。1=1cm、原点=足元中心、+Z が正面。
// 背筋を伸ばして座り、前足を揃え、しっぽを右回りに足元へ巻いている。首を少しかしげる。
window.MODELS = window.MODELS || {};
window.MODELS.cat_sitting = function () {
  const TAU = Math.PI * 2;
  const g = new THREE.Group();

  // ---------- 乱数(毎回同じ模様) ----------
  function rng(seed) { let s = seed >>> 0; return () => { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296; }; }
  function cv(w, h) { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; }
  function toTex(c, wrap) {
    const t = new THREE.CanvasTexture(c); t.anisotropy = 4;
    if (wrap) { t.wrapS = t.wrapT = THREE.RepeatWrapping; }
    return t;
  }

  // ---------- 毛色 ----------
  const COL = { top: '#c97a33', bot: '#e9a85f', dark: 'rgba(140,70,24,0.85)', white: '#f3ede2' };

  // 波打つ縞(u 方向に周期的なので継ぎ目が出ない)
  function bands(x, w, h, o, R) {
    const horiz = o.axis !== 'v';
    const L = horiz ? w : h, Wd = horiz ? h : w;
    for (let k = 0; k < o.n; k++) {
      const c0 = (o.a0 + (o.a1 - o.a0) * (k + 0.5 + (R() - 0.5) * 0.4) / o.n) * Wd;
      const th = o.thick * Wd / o.n * (0.7 + R() * 0.6);
      const f1 = 1 + Math.floor(R() * 3), f2 = 3 + Math.floor(R() * 4), f3 = 2 + Math.floor(R() * 3);
      const p1 = R() * TAU, p2 = R() * TAU, p3 = R() * TAU;
      const A = [], B = [];
      for (let s = 0; s <= L; s += 4) {
        const t = s / L * TAU;
        const cc = c0 + o.amp * Wd * (Math.sin(f1 * t + p1) * 0.6 + Math.sin(f2 * t + p2) * 0.4);
        const hw = th * Math.max(0.08, Math.sin(f3 * t + p3) * 0.5 + 0.6);
        A.push(horiz ? [s, cc - hw] : [cc - hw, s]);
        B.push(horiz ? [s, cc + hw] : [cc + hw, s]);
      }
      x.fillStyle = o.color || COL.dark;
      x.beginPath(); x.moveTo(A[0][0], A[0][1]);
      for (const p of A) x.lineTo(p[0], p[1]);
      for (let i = B.length - 1; i >= 0; i--) x.lineTo(B[i][0], B[i][1]);
      x.closePath(); x.fill();
    }
  }
  function blob(x, cx, cy, rx, ry, col, hard) {
    x.save(); x.translate(cx, cy); x.scale(rx, ry);
    const gr = x.createRadialGradient(0, 0, 0, 0, 0, 1);
    gr.addColorStop(0, col); gr.addColorStop(hard || 0.65, col); gr.addColorStop(1, 'rgba(243,237,226,0)');
    x.fillStyle = gr; x.beginPath(); x.arc(0, 0, 1, 0, TAU); x.fill(); x.restore();
  }
  function strokes(x, w, h, R, n, ang, cols, len) {
    x.lineWidth = 1; x.lineCap = 'round';
    for (let i = 0; i < n; i++) {
      const px = R() * w, py = R() * h, a = ang + (R() - 0.5) * 0.6, l = (len || 3) + R() * (len || 3) * 1.4;
      x.strokeStyle = cols[i % cols.length];
      x.beginPath(); x.moveTo(px, py); x.lineTo(px + Math.cos(a) * l, py + Math.sin(a) * l); x.stroke();
    }
  }
  // o: {w,h,seed,top,bot,bands:[...],paint(x,w,h,R),whites:[[cx,cy,rx,ry]],ang}
  function fur(o) {
    const w = o.w || 512, h = o.h || 256, R = rng(o.seed || 1), c = cv(w, h), x = c.getContext('2d');
    const gr = x.createLinearGradient(0, 0, 0, h);
    gr.addColorStop(0, o.top || COL.top); gr.addColorStop(1, o.bot || COL.bot);
    x.fillStyle = gr; x.fillRect(0, 0, w, h);
    for (let i = 0; i < 260; i++) { // 色ムラ
      const r = 6 + R() * 26; blob(x, R() * w, R() * h, r, r * (0.5 + R()), R() < 0.5 ? 'rgba(255,214,150,0.10)' : 'rgba(150,80,30,0.10)', 0.1);
    }
    (o.bands || []).forEach(b => bands(x, w, h, b, R));
    if (o.paint) o.paint(x, w, h, R);
    const ang = o.ang === undefined ? Math.PI / 2 : o.ang;
    strokes(x, w, h, R, w * h / 18, ang, ['rgba(255,226,175,0.22)', 'rgba(105,48,14,0.22)', 'rgba(255,240,210,0.14)']);
    (o.whites || []).forEach(q => blob(x, q[0], q[1], q[2], q[3], COL.white, q[4]));
    if (o.whites && o.whites.length) strokes(x, w, h, R, w * h / 40, ang, ['rgba(255,255,250,0.22)', 'rgba(175,140,105,0.10)'], 2.5);
    return toTex(c, true);
  }

  // 毛の凹凸(共通の bump)
  const bump = (function () {
    const c = cv(256, 256), x = c.getContext('2d'), R = rng(99);
    x.fillStyle = '#808080'; x.fillRect(0, 0, 256, 256);
    strokes(x, 256, 256, R, 9000, Math.PI / 2, ['rgba(255,255,255,0.35)', 'rgba(0,0,0,0.35)'], 3);
    const t = toTex(c, true); t.repeat.set(5, 3); return t;
  })();
  function furMat(map, extra) {
    return new THREE.MeshStandardMaterial(Object.assign({ map, roughness: 0.92, metalness: 0, bumpMap: bump, bumpScale: 0.035 }, extra || {}));
  }

  // ---------- テクスチャ(球の正面 +Z は u=0.25 → x=w/4) ----------
  const W = 512, H = 256, FX = W / 4;
  const tHip = fur({ seed: 3, bands: [{ n: 8, a0: 0.05, a1: 0.8, thick: 0.4, amp: 0.035 }], bot: '#eab070' });
  const tTorso = fur({ seed: 5, bands: [{ n: 9, a0: 0.04, a1: 0.85, thick: 0.36, amp: 0.03 }],
    whites: [[FX, H * 0.68, 92, 110, 0.6], [FX, H * 0.4, 62, 80, 0.5], [FX, H * 0.98, 120, 40, 0.5]] });
  const tNeck = fur({ seed: 7, bands: [{ n: 2, a0: 0.1, a1: 0.45, thick: 0.3, amp: 0.04 }],
    whites: [[FX, H * 0.72, 85, 110, 0.55]] });
  const tThigh = fur({ seed: 11, bands: [{ n: 5, a0: 0.05, a1: 0.85, thick: 0.5, amp: 0.05 }] });
  const tCheek = fur({ seed: 13, bands: [{ n: 2, a0: 0.3, a1: 0.7, thick: 0.35, amp: 0.05 }], bot: '#f0c08a' });
  const tWhite = fur({ seed: 17, top: '#f1eadf', bot: '#f6f1e8', w: 256, h: 128 });
  const tPaw = fur({ seed: 19, top: '#f2ebe0', bot: '#f7f2ea', w: 256, h: 128,
    paint(x, w, h) { // 指の割れ目
      x.strokeStyle = 'rgba(120,95,75,0.45)'; x.lineWidth = 2; x.lineCap = 'round';
      [-0.045, 0, 0.045].forEach(d => { x.beginPath(); x.moveTo((0.25 + d) * w, h * 0.42); x.lineTo((0.25 + d * 1.1) * w, h * 0.7); x.stroke(); });
    } });
  const tLeg = fur({ seed: 23, w: 256, h: 256, bands: [{ n: 6, a0: 0.02, a1: 0.58, thick: 0.38, amp: 0.03 }],
    paint(x, w, h, R) { // 白い靴下(ギザギザの境目)
      x.fillStyle = COL.white; x.beginPath(); x.moveTo(0, h);
      for (let s = 0; s <= w; s += 6) x.lineTo(s, h * 0.62 + Math.sin(s / w * TAU * 3) * 6 + (R() - 0.5) * 8);
      x.lineTo(w, h); x.closePath(); x.fill();
    } });
  const tTail = fur({ seed: 29, w: 512, h: 128, ang: 0, top: '#cd7d36', bot: '#d98d45',
    bands: [{ n: 9, a0: 0.02, a1: 0.9, thick: 0.5, amp: 0.012, axis: 'v' }],
    paint(x, w, h) { const gr = x.createLinearGradient(w * 0.9, 0, w, 0); gr.addColorStop(0, 'rgba(140,70,24,0)'); gr.addColorStop(0.3, 'rgba(130,62,20,0.9)'); gr.addColorStop(1, 'rgba(120,58,18,1)'); x.fillStyle = gr; x.fillRect(w * 0.9, 0, w * 0.1, h); } });
  const tHead = fur({ seed: 31,
    paint(x, w, h, R) {
      x.strokeStyle = COL.dark; x.lineCap = 'round';
      // 額の M 字と頭頂の縞
      [-3, -2, -1, 0, 1, 2, 3].forEach(k => {
        x.lineWidth = k === 0 ? 7 : 5.5;
        const bx = FX + k * 13, len = 62 - Math.abs(k) * 7;
        x.beginPath(); x.moveTo(FX + k * 4, 0); x.quadraticCurveTo(bx, 20, bx + k * 1.5, len); x.stroke();
      });
      x.lineWidth = 5; x.beginPath(); x.moveTo(FX - 30, 62); x.lineTo(FX - 15, 48); x.lineTo(FX, 60); x.lineTo(FX + 15, 48); x.lineTo(FX + 30, 62); x.stroke();
      // 後頭部の横縞
      bands(x, w, h, { n: 4, a0: 0.25, a1: 0.75, thick: 0.4, amp: 0.02 }, R);
      // 頬の縞(目尻から外へ)
      [-1, 1].forEach(sd => {
        [0, 1].forEach(i => {
          x.lineWidth = 5 - i; x.beginPath();
          x.moveTo(FX + sd * 50, 118 + i * 16); x.quadraticCurveTo(FX + sd * 75, 116 + i * 18, FX + sd * 100, 128 + i * 20); x.stroke();
        });
      });
    },
    whites: [[FX, 172, 58, 46, 0.55], [FX, 240, 80, 40, 0.5], [FX - 36, 106, 22, 9, 0.3], [FX + 36, 106, 22, 9, 0.3]] });
  // 耳
  const tEarIn = (function () {
    const c = cv(128, 128), x = c.getContext('2d'), R = rng(41);
    const gr = x.createLinearGradient(0, 0, 0, 128); gr.addColorStop(0, '#e7a3a0'); gr.addColorStop(1, '#d98c8c');
    x.fillStyle = gr; x.fillRect(0, 0, 128, 128);
    strokes(x, 128, 128, R, 260, -Math.PI / 2, ['rgba(255,250,240,0.55)', 'rgba(255,240,230,0.35)'], 5);
    return toTex(c);
  })();
  // 目(虹彩+縦長の瞳孔)。前は u=0.25
  const tEye = (function () {
    const c = cv(256, 128), x = c.getContext('2d'), R = rng(53), cx = 64, cy = 64;
    x.fillStyle = '#1c130d'; x.fillRect(0, 0, 256, 128);
    const gr = x.createRadialGradient(cx, cy, 4, cx, cy, 40);
    gr.addColorStop(0, '#f0cf52'); gr.addColorStop(0.45, '#d9a72c'); gr.addColorStop(0.85, '#8f9a2c'); gr.addColorStop(1, '#5e6a1e');
    x.fillStyle = gr; x.beginPath(); x.arc(cx, cy, 40, 0, TAU); x.fill();
    for (let i = 0; i < 160; i++) { // 虹彩の筋
      const a = R() * TAU, r0 = 10 + R() * 8, r1 = 28 + R() * 12;
      x.strokeStyle = R() < 0.5 ? 'rgba(255,240,160,0.18)' : 'rgba(90,60,10,0.2)'; x.lineWidth = 1;
      x.beginPath(); x.moveTo(cx + Math.cos(a) * r0, cy + Math.sin(a) * r0); x.lineTo(cx + Math.cos(a) * r1, cy + Math.sin(a) * r1); x.stroke();
    }
    x.strokeStyle = '#1c130d'; x.lineWidth = 4; x.beginPath(); x.arc(cx, cy, 40, 0, TAU); x.stroke();
    x.fillStyle = '#080503'; x.beginPath(); x.ellipse(cx, cy, 8, 29, 0, 0, TAU); x.fill();
    return toTex(c);
  })();

  // ---------- 形 ----------
  const SPH = new THREE.SphereGeometry(1, 48, 32);
  const SPH_LO = new THREE.SphereGeometry(1, 20, 14);
  function cutSphere(cut) { return new THREE.SphereGeometry(1, 40, 24, 0, TAU, 0, cut * Math.PI); }
  function add(par, geo, mat, p, s, r) {
    const m = new THREE.Mesh(geo, mat);
    if (p) m.position.set(p[0], p[1], p[2]);
    if (s) m.scale.set(s[0], s[1], s[2]);
    if (r) m.rotation.set(r[0], r[1], r[2]);
    m.castShadow = true; m.receiveShadow = true; par.add(m); return m;
  }

  const mHip = furMat(tHip), mTorso = furMat(tTorso), mNeck = furMat(tNeck), mThigh = furMat(tThigh);
  const mCheek = furMat(tCheek), mWhite = furMat(tWhite), mPaw = furMat(tPaw), mLeg = furMat(tLeg);
  const mTail = furMat(tTail), mHead = furMat(tHead);

  // 腰(底を平らに切った楕円体:切り口が y=0)
  const hipCut = 0.8, hipRy = 6.2;
  add(g, cutSphere(hipCut), mHip, [0, -Math.cos(hipCut * Math.PI) * hipRy, -2.6], [6.8, hipRy, 7.0]);
  // 太もも
  // 回転・拡大は形に焼き込む(外接箱が床より下に出ないように)
  function bake(geo, s, r) {
    const c = geo.clone(); c.scale(s[0], s[1], s[2]);
    c.applyMatrix4(new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(r[0], r[1], r[2])));
    return c;
  }
  [-1, 1].forEach(sd => add(g, bake(SPH, [2.8, 4.8, 5.2], [-0.3, 0, sd * -0.08]), mThigh, [sd * 4.5, 5.0, -0.6]));
  // 後ろ足(白)
  const footCut = 0.72;
  [-1, 1].forEach(sd => add(g, cutSphere(footCut), mWhite, [sd * 3.8, -Math.cos(footCut * Math.PI) * 0.95, 3.0], [1.45, 0.95, 2.7], [0, sd * -0.12, 0]));
  // 胴(胸を張る)
  add(g, SPH, mTorso, [0, 10.2, 0.8], [5.2, 7.0, 5.0], [0.12, 0, 0]);
  // 首
  add(g, SPH, mNeck, [0, 14.6, 2.2], [3.9, 3.4, 3.8]);
  // 前足
  // 前足は回転体(下が細く、肩で太く胸へ溶け込む)
  const legProf = [[0.01, 0], [1.15, 0.25], [1.2, 2], [1.25, 4], [1.35, 6], [1.5, 8], [1.55, 9.6], [1.3, 11], [0.8, 11.8], [0.01, 12.1]]
    .map(p => new THREE.Vector2(p[0], p[1]));
  const legGeo = new THREE.LatheGeometry(legProf, 20);
  [-1, 1].forEach(sd => add(g, legGeo, mLeg, [sd * 1.75, 0.4, 4.4], null, [-0.05, 0, 0]));
  [-1, 1].forEach(sd => add(g, cutSphere(footCut), mPaw, [sd * 1.75, -Math.cos(footCut * Math.PI) * 1.05, 5.5], [1.55, 1.05, 2.0]));

  // しっぽ(床の上を右回りに足元まで巻く。先へ細く)
  const tailPts = [
    [0, 2.7, -5.8], [0, 1.5, -8.0], [3.6, 1.4, -8.3], [6.8, 1.35, -5.6], [7.7, 1.3, -1.0],
    [6.8, 1.25, 3.0], [4.9, 1.3, 6.4], [2.2, 1.65, 8.4], [-0.4, 1.95, 8.7]
  ].map(p => new THREE.Vector3(p[0], p[1], p[2]));
  const tailCurve = new THREE.CatmullRomCurve3(tailPts);
  const TS = 140, TR = 14;
  const tailGeo = new THREE.TubeGeometry(tailCurve, TS, 1, TR, false);
  (function taper() {
    const pos = tailGeo.attributes.position, P = new THREE.Vector3();
    for (let i = 0; i <= TS; i++) {
      tailCurve.getPointAt(i / TS, P);
      const t = i / TS, r = 1.25 - 0.4 * t * t;
      for (let j = 0; j <= TR; j++) {
        const k = i * (TR + 1) + j;
        pos.setXYZ(k, P.x + (pos.getX(k) - P.x) * r, P.y + (pos.getY(k) - P.y) * r, P.z + (pos.getZ(k) - P.z) * r);
      }
    }
    pos.needsUpdate = true;
  })();
  add(g, tailGeo, mTail);
  const tipP = tailCurve.getPointAt(1);
  add(g, SPH_LO, furMat(tTail, { color: 0x8a4a1c }), [tipP.x, tipP.y, tipP.z], [0.85, 0.85, 0.85]);

  // ---------- 頭(首をかしげる) ----------
  const head = new THREE.Group();
  head.position.set(0, 18.0, 3.4);
  head.rotation.set(-0.05, 0.06, 0.16);
  g.add(head);
  add(head, SPH, mHead, [0, 0, 0], [4.9, 4.3, 4.5]);
  // 口元のふくらみと顎(白)
  [-1, 1].forEach(sd => add(head, SPH, mWhite, [sd * 0.95, -1.5, 4.1], [1.25, 1.0, 1.0]));
  add(head, SPH, mWhite, [0, -2.45, 3.5], [1.1, 0.8, 0.95]);
  // 鼻
  add(head, SPH_LO, new THREE.MeshStandardMaterial({ color: 0xd9827f, roughness: 0.35 }), [0, -0.68, 4.78], [0.58, 0.4, 0.45]);
  // 口(ω)
  const mMouth = new THREE.MeshStandardMaterial({ color: 0x5a3328, roughness: 0.6 });
  function line(par, pts, r, mat) {
    const cu = new THREE.CatmullRomCurve3(pts.map(p => new THREE.Vector3(p[0], p[1], p[2])));
    return add(par, new THREE.TubeGeometry(cu, 12, r, 5, false), mat);
  }
  line(head, [[0, -1.0, 5.05], [0, -1.35, 5.05], [0, -1.62, 4.98]], 0.06, mMouth);
  [-1, 1].forEach(sd => line(head, [[0, -1.6, 4.99], [sd * 0.45, -1.95, 4.98], [sd * 0.95, -1.78, 4.92]], 0.055, mMouth));
  // ひげ
  const mWh = new THREE.MeshStandardMaterial({ color: 0xf7f4ee, roughness: 0.45 });
  [-1, 1].forEach(sd => {
    [0.45, 0, -0.45].forEach((dy, i) => {
      const s = [sd * 1.5, -1.35 + dy * 0.6, 4.6];
      line(head, [s, [s[0] + sd * 2.6, s[1] + dy * 0.9 + 0.15, s[2] + 0.1], [s[0] + sd * 5.6, s[1] + dy * 2.0 - 0.5, s[2] - 0.9 - i * 0.3]], 0.035, mWh);
    });
    // 眉のひげ
    line(head, [[sd * 1.6, 1.9, 3.95], [sd * 2.6, 3.0, 4.0], [sd * 3.6, 3.6, 3.4]], 0.028, mWh);
  });
  // 目(縁取り+瞳+うるみの光)
  const mEye = new THREE.MeshPhysicalMaterial({ map: tEye, roughness: 0.12, metalness: 0, clearcoat: 1, clearcoatRoughness: 0.04 });
  const mRim = new THREE.MeshStandardMaterial({ color: 0x2e1d12, roughness: 0.7 });
  const mGlint = new THREE.MeshBasicMaterial({ color: 0xffffff });
  [-1, 1].forEach(sd => {
    const e = new THREE.Group();
    e.position.set(sd * 1.85, 0.55, 4.0);
    e.rotation.set(-0.08, sd * 0.32, 0);
    head.add(e);
    add(e, SPH_LO, mRim, [0, -0.02, -0.05], [1.22, 1.13, 0.5]);
    add(e, SPH, mEye, [0, 0, 0], [1.08, 1.02, 0.5]);
    add(e, SPH_LO, mGlint, [-0.38, 0.42, 0.5], [0.22, 0.22, 0.08]);
    add(e, SPH_LO, mGlint, [0.3, -0.35, 0.53], [0.09, 0.09, 0.04]);
  });
  // 耳(後ろ半分の殻。内側はピンク)
  const earOut = new THREE.ConeGeometry(2.35, 3.6, 20, 1, true, Math.PI / 2, Math.PI);
  const mEarOut = furMat(tCheek, { side: THREE.FrontSide });
  const mEarIn = new THREE.MeshStandardMaterial({ map: tEarIn, roughness: 0.75, side: THREE.BackSide });
  [-1, 1].forEach(sd => {
    const ear = new THREE.Group();
    ear.position.set(sd * 2.6, 3.0, -0.4);
    ear.rotation.set(-0.12, sd * 0.25, sd * -0.32);
    head.add(ear);
    add(ear, earOut, mEarOut, [0, 1.95, 0], [1, 1, 0.62]);
    add(ear, earOut, mEarIn, [0, 1.85, 0.06], [0.88, 0.94, 0.52]);
  });

  g.userData.colliders = [[-7.5, 0, -9.6, 7.5, 17, 9], [-5.5, 14, -1.5, 5.5, 25.5, 9]];
  return g;
};
