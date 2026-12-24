// monstera_pot.js — モンステラの鉢植え(素焼き鉢 径30cm + 受け皿 + 土 + 茎12本 + 切れ込みと穴のある葉12枚)
// 1=1cm / 原点=受け皿の底の中心(y=0) / 正面 +Z / Three.js r128 / 全高 約100cm
window.MODELS = window.MODELS || {};
window.MODELS.monstera_pot = function () {
  const g = new THREE.Group();
  g.name = 'monstera_pot';

  // ---------- 決まった乱数(毎回同じ見た目) ----------
  function rng(seed) {
    let a = seed >>> 0;
    return function () {
      a = (a + 0x6D2B79F5) >>> 0;
      let t = a;
      t = Math.imul(t ^ (t >>> 15), t | 1);
      t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  function mkCanvas(w, h) {
    const c = document.createElement('canvas');
    c.width = w; c.height = h;
    return c;
  }
  function tex(c, repeat) {
    const t = new THREE.CanvasTexture(c);
    if (repeat) { t.wrapS = THREE.RepeatWrapping; t.wrapT = THREE.RepeatWrapping; }
    t.anisotropy = 4;
    return t;
  }
  function add(mesh, parent) {
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    (parent || g).add(mesh);
    return mesh;
  }

  // ---------- 素焼き鉢のテクスチャ(縦方向 v = 高さ y/32) ----------
  const POT_H = 32;
  function potTexture() {
    const S = 512, c = mkCanvas(S, S), x = c.getContext('2d'), r = rng(11);
    x.fillStyle = '#c4673a'; x.fillRect(0, 0, S, S);
    // 大きなムラ(横方向にまわり込む)
    for (let i = 0; i < 70; i++) {
      const cx = r() * S, cy = r() * S, rad = 25 + r() * 70;
      const dark = r() < 0.5;
      for (const ox of [-S, 0, S]) {
        const gr = x.createRadialGradient(cx + ox, cy, 0, cx + ox, cy, rad);
        gr.addColorStop(0, dark ? 'rgba(120,52,28,0.20)' : 'rgba(235,150,100,0.18)');
        gr.addColorStop(1, 'rgba(0,0,0,0)');
        x.fillStyle = gr; x.fillRect(cx + ox - rad, cy - rad, rad * 2, rad * 2);
      }
    }
    // 細かい粒(焼きの粗さ)
    for (let i = 0; i < 9000; i++) {
      const dark = r() < 0.55;
      x.fillStyle = dark ? 'rgba(100,40,20,' + (0.10 + r() * 0.2) + ')' : 'rgba(240,170,120,' + (0.10 + r() * 0.2) + ')';
      const s = 1 + r() * 2;
      x.fillRect(r() * S, r() * S, s, s);
    }
    // ろくろ目(横の細い線)
    for (let i = 0; i < 46; i++) {
      const y = r() * S, dark = r() < 0.6;
      x.strokeStyle = dark ? 'rgba(90,35,15,' + (0.08 + r() * 0.1) + ')' : 'rgba(250,190,140,' + (0.08 + r() * 0.1) + ')';
      x.lineWidth = 0.8 + r() * 1.6;
      x.beginPath(); x.moveTo(0, y);
      for (let px = 0; px <= S; px += 64) x.lineTo(px, y + (r() - 0.5) * 1.5);
      x.stroke();
    }
    // 下ほど湿って暗い
    const wet = x.createLinearGradient(0, S * (1 - 16 / POT_H), 0, S);
    wet.addColorStop(0, 'rgba(60,28,18,0)'); wet.addColorStop(1, 'rgba(60,28,18,0.38)');
    x.fillStyle = wet; x.fillRect(0, S * (1 - 16 / POT_H), S, S);
    // 底のほうに薄い緑のコケ
    for (let i = 0; i < 26; i++) {
      const cx = 20 + r() * (S - 40), cy = S - 10 - r() * 70, rad = 10 + r() * 28;
      const gr = x.createRadialGradient(cx, cy, 0, cx, cy, rad);
      gr.addColorStop(0, 'rgba(70,95,45,0.28)'); gr.addColorStop(1, 'rgba(70,95,45,0)');
      x.fillStyle = gr; x.fillRect(cx - rad, cy - rad, rad * 2, rad * 2);
    }
    // 縁まわりの白い粉(水に溶けた塩)
    const salt = x.createLinearGradient(0, 0, 0, 150);
    salt.addColorStop(0, 'rgba(236,222,200,0.55)'); salt.addColorStop(1, 'rgba(236,222,200,0)');
    x.fillStyle = salt; x.fillRect(0, 0, S, 150);
    for (let i = 0; i < 38; i++) {
      const px = 8 + r() * (S - 16), py = 20 + r() * 40, len = 25 + r() * 80, w = 2 + r() * 5;
      const gr = x.createLinearGradient(0, py, 0, py + len);
      gr.addColorStop(0, 'rgba(240,228,206,0.55)'); gr.addColorStop(1, 'rgba(240,228,206,0)');
      x.fillStyle = gr; x.fillRect(px, py, w, len);
    }
    // 縁の上端はやや明るい
    x.fillStyle = 'rgba(245,200,160,0.18)'; x.fillRect(0, 0, S, 10);
    return tex(c, true);
  }

  // ---------- 土のテクスチャ ----------
  function soilTexture() {
    const S = 512, c = mkCanvas(S, S), x = c.getContext('2d'), r = rng(23);
    x.fillStyle = '#3b2a1d'; x.fillRect(0, 0, S, S);
    for (let i = 0; i < 40; i++) {
      const cx = r() * S, cy = r() * S, rad = 30 + r() * 60;
      const gr = x.createRadialGradient(cx, cy, 0, cx, cy, rad);
      gr.addColorStop(0, r() < 0.5 ? 'rgba(20,12,8,0.35)' : 'rgba(110,80,55,0.25)');
      gr.addColorStop(1, 'rgba(0,0,0,0)');
      x.fillStyle = gr; x.fillRect(cx - rad, cy - rad, rad * 2, rad * 2);
    }
    for (let i = 0; i < 12000; i++) {
      const v = r();
      x.fillStyle = v < 0.5 ? 'rgba(15,9,6,0.5)' : (v < 0.85 ? 'rgba(95,68,46,0.45)' : 'rgba(140,105,75,0.4)');
      const s = 1 + r() * 2.5; x.fillRect(r() * S, r() * S, s, s);
    }
    // パーライト(白い粒)
    for (let i = 0; i < 160; i++) {
      x.fillStyle = 'rgba(224,220,205,' + (0.6 + r() * 0.4) + ')';
      const s = 1.5 + r() * 3; x.beginPath(); x.ellipse(r() * S, r() * S, s, s * 0.75, r() * 3, 0, 6.3); x.fill();
    }
    // バークチップ
    for (let i = 0; i < 60; i++) {
      x.save(); x.translate(r() * S, r() * S); x.rotate(r() * 6.28);
      x.fillStyle = 'rgba(' + (80 + r() * 30) + ',' + (50 + r() * 20) + ',30,0.95)';
      x.fillRect(-5 - r() * 6, -2 - r() * 2, 10 + r() * 12, 4 + r() * 4);
      x.restore();
    }
    return tex(c, true);
  }

  // ---------- 茎のテクスチャ(縦すじ。TubeGeometry は u=長さ, v=周) ----------
  function stemTexture() {
    const c = mkCanvas(64, 64), x = c.getContext('2d'), r = rng(31);
    x.fillStyle = '#4f8f3d'; x.fillRect(0, 0, 64, 64);
    for (let i = 0; i < 22; i++) {
      const y = r() * 64;
      x.fillStyle = r() < 0.5 ? 'rgba(30,80,30,0.35)' : 'rgba(150,200,110,0.30)';
      x.fillRect(0, y, 64, 1 + r() * 3);
    }
    for (let i = 0; i < 120; i++) {
      x.fillStyle = 'rgba(25,60,25,0.25)'; x.fillRect(r() * 64, r() * 64, 1 + r() * 2, 1);
    }
    return tex(c, true);
  }

  // ---------- 葉の形(cm, 切れ込み5対 + 穴4対)。原点=葉柄がつく切れ込み。+y が葉先 ----------
  const L0 = 38, W0 = 34;
  const SLITS = [0.30, 0.44, 0.57, 0.69, 0.80];
  const SD = 0.022;
  const wFn = function (s) { return (W0 / 2) * Math.pow(Math.sin(Math.PI * Math.pow(s, 0.72)), 0.8); };
  const yFn = function (s) { return L0 * (1.04 * s - 0.12); };
  function leafOutline() {
    const items = [];
    for (let s = 0.05; s <= 0.985; s += 0.02) {
      if (SLITS.some(function (s0) { return Math.abs(s - s0) < SD + 0.012; })) continue;
      items.push({ k: s, p: [[wFn(s), yFn(s)]] });
    }
    SLITS.forEach(function (s0) {
      const a = s0 - SD, b = s0 + SD;
      items.push({ k: s0, p: [
        [wFn(a), yFn(a)],
        [0.25 * wFn(s0), yFn(s0 - 0.07)],
        [wFn(b), yFn(b)]] });
    });
    items.sort(function (a, b) { return a.k - b.k; });
    const right = [[0, 0]];
    items.forEach(function (it) { it.p.forEach(function (q) { right.push(q); }); });
    right.push([0, yFn(1)]);
    const pts = right.slice();
    for (let i = right.length - 2; i >= 1; i--) pts.push([-right[i][0], right[i][1]]);
    // 穴
    const holes = [];
    for (let k = 0; k < 4; k++) {
      const sh = SLITS[k] + 0.028, hx = 0.58 * wFn(sh), hy = yFn(sh);
      [1, -1].forEach(function (sg) {
        const poly = [];
        for (let a = 0; a < 14; a++) {
          const t = a / 14 * Math.PI * 2;
          const ex = 1.9 * Math.cos(t), ey = 1.0 * Math.sin(t), rot = 0.25;
          const qx = hx + ex * Math.cos(rot) - ey * Math.sin(rot);
          const qy = hy + ex * Math.sin(rot) + ey * Math.cos(rot);
          poly.push([sg * qx, qy]);
        }
        holes.push(poly);
      });
    }
    return { pts: pts, holes: holes };
  }
  const OUT = leafOutline();
  const BB = { x0: -W0 / 2 - 0.6, x1: W0 / 2 + 0.6, y0: -3.4, y1: yFn(1) + 0.5 };
  const TS = 512;
  function toC(px, py) {
    return [(px - BB.x0) / (BB.x1 - BB.x0) * TS, (1 - (py - BB.y0) / (BB.y1 - BB.y0)) * TS];
  }
  function leafPath(x) {
    x.beginPath();
    OUT.pts.forEach(function (p, i) { const q = toC(p[0], p[1]); if (i) x.lineTo(q[0], q[1]); else x.moveTo(q[0], q[1]); });
    x.closePath();
    OUT.holes.forEach(function (h) {
      h.forEach(function (p, i) { const q = toC(p[0], p[1]); if (i) x.lineTo(q[0], q[1]); else x.moveTo(q[0], q[1]); });
      x.closePath();
    });
  }
  // 形を白で描いたマスク(alphaMap は緑チャンネルを使う)
  function leafAlpha() {
    const c = mkCanvas(TS, TS), x = c.getContext('2d');
    x.fillStyle = '#000'; x.fillRect(0, 0, TS, TS);
    x.fillStyle = '#fff'; leafPath(x); x.fill('evenodd');
    return tex(c, false);
  }
  // 葉の色・葉脈・明暗(全面を塗る。形の外は alphaMap で切る)
  function leafTexture(seed, o) {
    const c = mkCanvas(TS, TS), x = c.getContext('2d'), r = rng(seed);
    x.fillStyle = o.base; x.fillRect(0, 0, TS, TS);
    for (let i = 0; i < 150; i++) {
      const cx = r() * TS, cy = r() * TS, rad = 18 + r() * 55;
      const gr = x.createRadialGradient(cx, cy, 0, cx, cy, rad);
      gr.addColorStop(0, r() < 0.5 ? o.dark : o.light); gr.addColorStop(1, 'rgba(0,0,0,0)');
      x.fillStyle = gr; x.fillRect(cx - rad, cy - rad, rad * 2, rad * 2);
    }
    // 中肋まわりを明るく
    const m0 = toC(0, 0), m1 = toC(0, yFn(1));
    const mg = x.createLinearGradient(m0[0] - 55, 0, m0[0] + 55, 0);
    mg.addColorStop(0, 'rgba(0,0,0,0)'); mg.addColorStop(0.5, o.mid); mg.addColorStop(1, 'rgba(0,0,0,0)');
    x.fillStyle = mg; x.fillRect(m0[0] - 55, 0, 110, TS);
    // 側脈(切れ込みの間の帯の中心を通る)
    const S = [0.17].concat(SLITS, [0.90]);
    S.forEach(function (s0) {
      const se = Math.min(s0 + 0.065, 0.95);
      [1, -1].forEach(function (sg) {
        const a = toC(0, yFn(s0 - 0.04)), b = toC(sg * 0.96 * wFn(se), yFn(se));
        const cm = toC(sg * 0.5 * wFn(se), yFn(s0 + 0.0));
        x.beginPath(); x.moveTo(a[0], a[1]); x.quadraticCurveTo(cm[0], cm[1], b[0], b[1]);
        x.strokeStyle = o.vdark; x.lineWidth = 4.5; x.stroke();
        x.strokeStyle = o.vein; x.lineWidth = 2; x.stroke();
        // 細い枝脈
        for (let k = 0; k < 4; k++) {
          const t = 0.2 + k * 0.2;
          const px = (1 - t) * (1 - t) * a[0] + 2 * (1 - t) * t * cm[0] + t * t * b[0];
          const py = (1 - t) * (1 - t) * a[1] + 2 * (1 - t) * t * cm[1] + t * t * b[1];
          x.beginPath(); x.moveTo(px, py); x.lineTo(px + sg * 16, py - 14);
          x.moveTo(px, py); x.lineTo(px + sg * 12, py + 14);
          x.strokeStyle = o.vein2; x.lineWidth = 1; x.stroke();
        }
      });
    });
    // 中肋
    x.beginPath(); x.moveTo(m0[0], m0[1] + 6); x.lineTo(m1[0], m1[1]);
    x.strokeStyle = o.vdark; x.lineWidth = 9; x.stroke();
    x.strokeStyle = o.rib; x.lineWidth = 5; x.stroke();
    // 縁をわずかに濃く
    leafPath(x); x.strokeStyle = o.edge; x.lineWidth = 5; x.stroke();
    // 小さな斑点・黄ばみ
    if (o.blemish) {
      for (let i = 0; i < 9; i++) {
        const cx = r() * TS, cy = r() * TS * 0.7, rad = 14 + r() * 36;
        const gr = x.createRadialGradient(cx, cy, 0, cx, cy, rad);
        gr.addColorStop(0, 'rgba(150,130,40,0.55)'); gr.addColorStop(1, 'rgba(150,130,40,0)');
        x.fillStyle = gr; x.fillRect(cx - rad, cy - rad, rad * 2, rad * 2);
      }
      const tg = x.createRadialGradient(m1[0], m1[1] + 30, 0, m1[0], m1[1] + 30, 90);
      tg.addColorStop(0, 'rgba(120,85,30,0.65)'); tg.addColorStop(1, 'rgba(120,85,30,0)');
      x.fillStyle = tg; x.fillRect(m1[0] - 100, m1[1] - 40, 200, 200);
    }
    for (let i = 0; i < 40; i++) {
      x.fillStyle = 'rgba(20,50,25,0.25)'; x.beginPath(); x.arc(r() * TS, r() * TS, 1 + r() * 2.5, 0, 6.3); x.fill();
    }
    return tex(c, false);
  }

  const alphaTex = leafAlpha();
  const LEAF_STYLES = {
    A: leafTexture(41, { base: '#2f7338', dark: 'rgba(15,60,25,0.35)', light: 'rgba(90,160,70,0.30)', mid: 'rgba(110,170,80,0.40)', vein: 'rgba(150,205,120,0.65)', vein2: 'rgba(130,190,105,0.35)', vdark: 'rgba(15,55,25,0.30)', rib: 'rgba(170,215,130,0.85)', edge: 'rgba(15,60,25,0.35)' }),
    B: leafTexture(57, { base: '#2a6c40', dark: 'rgba(10,55,35,0.35)', light: 'rgba(80,150,90,0.28)', mid: 'rgba(100,165,95,0.38)', vein: 'rgba(140,200,130,0.60)', vein2: 'rgba(120,185,115,0.30)', vdark: 'rgba(10,50,30,0.30)', rib: 'rgba(165,210,140,0.85)', edge: 'rgba(10,55,35,0.35)' }),
    Y: leafTexture(63, { base: '#5a9a3a', dark: 'rgba(40,100,30,0.30)', light: 'rgba(160,210,90,0.35)', mid: 'rgba(180,225,110,0.45)', vein: 'rgba(210,240,150,0.70)', vein2: 'rgba(190,230,130,0.40)', vdark: 'rgba(40,90,30,0.25)', rib: 'rgba(225,245,160,0.90)', edge: 'rgba(40,100,30,0.30)' }),
    O: leafTexture(79, { base: '#2f7036', dark: 'rgba(15,55,25,0.35)', light: 'rgba(90,150,60,0.30)', mid: 'rgba(110,165,75,0.38)', vein: 'rgba(150,200,110,0.60)', vein2: 'rgba(130,180,95,0.30)', vdark: 'rgba(15,50,25,0.30)', rib: 'rgba(170,210,120,0.80)', edge: 'rgba(60,50,15,0.45)', blemish: true })
  };
  const leafMats = {};
  Object.keys(LEAF_STYLES).forEach(function (k) {
    leafMats[k] = new THREE.MeshStandardMaterial({
      map: LEAF_STYLES[k], alphaMap: alphaTex, alphaTest: 0.5,
      side: THREE.DoubleSide, roughness: 0.5, metalness: 0.0,
      emissive: 0xffffff, emissiveMap: LEAF_STYLES[k], emissiveIntensity: 0.16
    });
  });

  // 曲げた葉のメッシュ用ジオメトリ(中肋にそって先がたれ、両縁は少し持ち上がる)
  function leafGeometry(droop) {
    const gw = BB.x1 - BB.x0, gh = BB.y1 - BB.y0;
    const geo = new THREE.PlaneGeometry(gw, gh, 14, 22);
    const p = geo.attributes.position;
    for (let i = 0; i < p.count; i++) {
      const x = p.getX(i) + (BB.x0 + BB.x1) / 2;
      const y = p.getY(i) + (BB.y0 + BB.y1) / 2;
      const t = Math.max(0, y) / yFn(1);
      const z = -droop * L0 * t * t + 0.0045 * x * x * (0.4 + 0.6 * (1 - t)) + 0.35 * Math.sin(y * 0.35 + x * 0.1) * 0.6;
      p.setXYZ(i, x, y, z);
    }
    geo.computeVertexNormals();
    return geo;
  }

  // ---------- 受け皿・鉢・土 ----------
  const potMat = new THREE.MeshStandardMaterial({ map: potTexture(), roughness: 0.92, metalness: 0.0, side: THREE.DoubleSide });
  function lathe(prof, seg) {
    const pts = prof.map(function (q) { return new THREE.Vector2(q[0], q[1]); });
    const geo = new THREE.LatheGeometry(pts, seg);
    const uv = geo.attributes.uv, pos = geo.attributes.position;
    for (let i = 0; i < uv.count; i++) uv.setY(i, Math.min(1, Math.max(0, pos.getY(i) / POT_H)));
    return geo;
  }
  // 受け皿(外径 約29.6cm・高さ 3.3cm)
  add(new THREE.Mesh(lathe([
    [0.01, 0], [10.4, 0], [11.4, 0.35], [14.4, 3.0], [14.8, 3.3], [14.3, 3.35],
    [13.7, 3.1], [11.2, 1.3], [0.01, 1.2]
  ], 48), potMat));
  // 鉢(口径 約31cm・高さ 28.6cm、縁に厚いふち)
  add(new THREE.Mesh(lathe([
    [0.01, 1.2], [9.6, 1.2], [10.2, 1.8], [14.0, 24.6], [15.3, 25.0], [15.7, 25.8], [15.7, 28.6],
    [15.3, 29.8], [14.0, 29.8], [13.6, 29.2], [13.4, 28.4], [9.0, 4.0], [0.01, 3.6]
  ], 48), potMat));
  // 土(まん中が少しもりあがる)
  (function () {
    const geo = new THREE.RingGeometry(0.01, 13.4, 40, 8);
    geo.rotateX(-Math.PI / 2);
    const p = geo.attributes.position;
    for (let i = 0; i < p.count; i++) {
      const x = p.getX(i), z = p.getZ(i), rr = Math.sqrt(x * x + z * z) / 13.4;
      p.setY(i, 27.4 + 1.1 * (1 - rr * rr) + 0.22 * Math.sin(x * 0.9) * Math.sin(z * 1.1) - 0.3 * rr * rr * rr);
    }
    geo.computeVertexNormals();
    const m = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ map: soilTexture(), roughness: 1.0, metalness: 0.0, side: THREE.DoubleSide }));
    add(m);
  })();

  // ---------- 茎と葉 ----------
  const stemMat = new THREE.MeshStandardMaterial({ map: stemTexture(), roughness: 0.6, metalness: 0.0 });
  // [方位°, 葉柄の先の高さ, 軸からの距離, 葉の仰角°, 大きさ, 質感, ミラー, 茎の太さ]
  const SPEC = [
    [  0, 73,  6, 62, 0.75, 'Y',  1, 0.55],
    [137, 60, 13, 30, 0.85, 'A',  1, 0.65],
    [275, 50, 16, 14, 0.90, 'B', -1, 0.65],
    [ 52, 68,  9, 42, 0.80, 'A', -1, 0.60],
    [190, 42, 15, -5, 0.95, 'O',  1, 0.70],
    [327, 77, 10, 50, 0.78, 'B',  1, 0.60],
    [105, 53, 17, 22, 0.85, 'A', -1, 0.62],
    [242, 46, 11,  8, 0.88, 'B',  1, 0.65],
    [ 20, 68, 14, 32, 0.80, 'A',  1, 0.60],
    [165, 38, 13,-10, 0.90, 'O', -1, 0.68],
    [300, 62,  7, 55, 0.78, 'B', -1, 0.58],
    [ 80, 48, 18, 18, 0.82, 'A',  1, 0.62]
  ];
  const stemCurves = [];
  SPEC.forEach(function (s, i) {
    const phi = s[0] * Math.PI / 180, e = s[3] * Math.PI / 180;
    const d = new THREE.Vector3(Math.sin(phi), 0, Math.cos(phi));
    const ht = s[1], rr = s[2];
    const r0 = 1.2 + (i % 4) * 1.3, base = 26;
    const pts = [
      new THREE.Vector3(d.x * r0, base, d.z * r0),
      new THREE.Vector3(d.x * (r0 + rr * 0.15), base + (ht - base) * 0.45, d.z * (r0 + rr * 0.15)),
      new THREE.Vector3(d.x * rr * 0.62, ht - (ht - base) * 0.12, d.z * rr * 0.62),
      new THREE.Vector3(d.x * rr, ht, d.z * rr)
    ];
    const curve = new THREE.CatmullRomCurve3(pts);
    stemCurves.push(curve);
    const tube = new THREE.TubeGeometry(curve, 12, s[7], 6, false);
    add(new THREE.Mesh(tube, stemMat));
    // 葉
    const droop = 0.30 - s[3] * 0.0035;
    const leaf = new THREE.Mesh(leafGeometry(droop), leafMats[s[5]]);
    leaf.position.copy(pts[3]);
    leaf.rotation.order = 'YXZ';
    const roll = (((i * 53) % 11) - 5) * 0.045;
    leaf.rotation.set(-(Math.PI / 2 - e), phi + Math.PI, roll);
    leaf.scale.set(s[4] * s[6], s[4], s[4]);
    add(leaf);
  });

  // ---------- 気根(茎から垂れて土にもぐる) ----------
  const rootMat = new THREE.MeshStandardMaterial({ color: 0x8c6c4a, roughness: 0.9, metalness: 0.0 });
  [4, 1].forEach(function (idx, n) {
    const c = stemCurves[idx];
    const a = c.getPoint(0.38 + 0.1 * n), b = c.getPoint(0.15);
    const out = new THREE.Vector3(a.x, 0, a.z).normalize();
    const pts = [
      a.clone(),
      new THREE.Vector3(a.x + out.x * 4, a.y - 6, a.z + out.z * 4),
      new THREE.Vector3(b.x + out.x * 6.5, 33 - 3 * n, b.z + out.z * 6.5),
      new THREE.Vector3(b.x + out.x * 7.5, 27.8, b.z + out.z * 7.5)
    ];
    add(new THREE.Mesh(new THREE.TubeGeometry(new THREE.CatmullRomCurve3(pts), 10, 0.25, 5, false), rootMat));
  });

  // 当たり判定: 鉢と、茎のあつまり
  g.userData.colliders = [
    [-15.8, 0, -15.8, 15.8, 29.8, 15.8],
    [-8, 29.8, -8, 8, 70, 8]
  ];
  return g;
};
