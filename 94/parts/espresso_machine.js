// エスプレッソマシン(2グループ業務用) — カフェの小物・設備シリーズ
// 1=1cm / 原点=足元中心(底面 y=0) / 正面 +Z / Three.js r128
// 寸法: 幅75 × 奥行き55(ポルタフィルターの持ち手まで) × 高さ約50(天面のカップまで)
window.MODELS = window.MODELS || {};
window.MODELS.espresso_machine = function () {
  const g = new THREE.Group();
  g.name = 'espresso_machine';

  // ---------- テクスチャ ----------
  function canvas(w, h) { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; }
  function rnd(seed) { let s = seed; return function () { s = (s * 16807) % 2147483647; return (s - 1) / 2147483646; }; }

  // ブラシ仕上げのステンレス(細かい横筋)
  function brushedTex() {
    const c = canvas(512, 512), x = c.getContext('2d'), r = rnd(7);
    x.fillStyle = '#eef0f2'; x.fillRect(0, 0, 512, 512);
    for (let i = 0; i < 2600; i++) {
      const y = r() * 512, len = 40 + r() * 400, sx = r() * 512, v = 175 + r() * 80 | 0;
      x.strokeStyle = 'rgba(' + v + ',' + (v + 3) + ',' + (v + 6) + ',' + (0.12 + r() * 0.3) + ')';
      x.lineWidth = r() < 0.8 ? 1 : 2;
      x.beginPath(); x.moveTo(sx, y); x.lineTo(sx + len, y); x.stroke();
      x.beginPath(); x.moveTo(sx - 512, y); x.lineTo(sx - 512 + len, y); x.stroke();
    }
    const t = new THREE.CanvasTexture(c);
    t.wrapS = t.wrapT = THREE.RepeatWrapping;
    return t;
  }
  // 塗装パネル(ごく弱い色ムラ)
  function paintTex() {
    const c = canvas(256, 256), x = c.getContext('2d'), r = rnd(19);
    x.fillStyle = '#ffffff'; x.fillRect(0, 0, 256, 256);
    for (let i = 0; i < 500; i++) {
      x.fillStyle = 'rgba(0,0,0,' + (r() * 0.02) + ')';
      x.beginPath(); x.arc(r() * 256, r() * 256, 4 + r() * 18, 0, Math.PI * 2); x.fill();
    }
    const t = new THREE.CanvasTexture(c);
    t.wrapS = t.wrapT = THREE.RepeatWrapping;
    return t;
  }
  // 圧力計の文字盤(目盛り・数字・赤帯・針)
  function dialTex(max, step, label, value, redFrom) {
    const S = 256, c = canvas(S, S), x = c.getContext('2d'), cx = S / 2, cy = S / 2;
    x.fillStyle = '#f6f1e4'; x.beginPath(); x.arc(cx, cy, S / 2, 0, Math.PI * 2); x.fill();
    const a0 = Math.PI * 0.75, a1 = Math.PI * 2.25;
    const ang = function (v) { return a0 + (a1 - a0) * (v / max); };
    // 赤帯
    x.strokeStyle = '#c8322a'; x.lineWidth = 10;
    x.beginPath(); x.arc(cx, cy, 98, ang(redFrom), ang(max)); x.stroke();
    // 緑帯(適正域)
    x.strokeStyle = '#3f8a5a';
    x.beginPath(); x.arc(cx, cy, 98, ang(redFrom * 0.7), ang(redFrom * 0.95)); x.stroke();
    // 目盛り
    x.strokeStyle = '#222'; x.fillStyle = '#222';
    const minor = step / 5;
    for (let v = 0; v <= max + 1e-6; v += minor) {
      const a = ang(v), major = Math.abs(v / step - Math.round(v / step)) < 1e-6;
      const r1 = major ? 80 : 88, r2 = 104;
      x.lineWidth = major ? 4 : 1.6;
      x.beginPath(); x.moveTo(cx + Math.cos(a) * r1, cy + Math.sin(a) * r1);
      x.lineTo(cx + Math.cos(a) * r2, cy + Math.sin(a) * r2); x.stroke();
      if (major) {
        x.font = 'bold 22px sans-serif'; x.textAlign = 'center'; x.textBaseline = 'middle';
        x.fillText(String(Math.round(v * 10) / 10), cx + Math.cos(a) * 62, cy + Math.sin(a) * 62);
      }
    }
    x.font = 'bold 15px serif'; x.textAlign = 'center';
    x.fillText(label, cx, cy - 34);
    x.font = '14px sans-serif'; x.fillText('bar', cx, cy + 34);
    // 針
    const a = ang(value);
    x.strokeStyle = '#b0201a'; x.lineWidth = 5; x.lineCap = 'round';
    x.beginPath(); x.moveTo(cx - Math.cos(a) * 18, cy - Math.sin(a) * 18);
    x.lineTo(cx + Math.cos(a) * 92, cy + Math.sin(a) * 92); x.stroke();
    x.fillStyle = '#222'; x.beginPath(); x.arc(cx, cy, 10, 0, Math.PI * 2); x.fill();
    // 外周の影
    const gr = x.createRadialGradient(cx, cy, 100, cx, cy, 128);
    gr.addColorStop(0, 'rgba(0,0,0,0)'); gr.addColorStop(1, 'rgba(0,0,0,0.35)');
    x.fillStyle = gr; x.beginPath(); x.arc(cx, cy, 128, 0, Math.PI * 2); x.fill();
    return new THREE.CanvasTexture(c);
  }
  // 銘板(真鍮)
  function plateTex(w, h, big, small) {
    const c = canvas(w, h), x = c.getContext('2d'), r = rnd(3);
    const gr = x.createLinearGradient(0, 0, 0, h);
    gr.addColorStop(0, '#f1d38a'); gr.addColorStop(0.5, '#c99b45'); gr.addColorStop(1, '#e7c574');
    x.fillStyle = gr; x.fillRect(0, 0, w, h);
    for (let i = 0; i < 300; i++) {
      x.strokeStyle = 'rgba(255,240,200,' + r() * 0.25 + ')';
      const y = r() * h; x.beginPath(); x.moveTo(0, y); x.lineTo(w, y); x.stroke();
    }
    x.strokeStyle = '#6b4b17'; x.lineWidth = 4; x.strokeRect(6, 6, w - 12, h - 12);
    x.fillStyle = '#3a2a0e'; x.textAlign = 'center'; x.textBaseline = 'middle';
    x.font = 'bold ' + Math.round(h * 0.46) + 'px Georgia, serif';
    x.fillText(big, w / 2, h * (small ? 0.42 : 0.52));
    if (small) { x.font = Math.round(h * 0.18) + 'px sans-serif'; x.fillText(small, w / 2, h * 0.78); }
    return new THREE.CanvasTexture(c);
  }
  // カップウォーマーの天板(パンチング)
  function perfTex() {
    const c = canvas(256, 256), x = c.getContext('2d');
    x.drawImage(brushed.image, 0, 0, 256, 256);
    x.fillStyle = 'rgba(40,42,46,0.85)';
    for (let i = 0; i < 16; i++) for (let j = 0; j < 16; j++) {
      x.beginPath(); x.arc(8 + i * 16 + (j % 2) * 8, 8 + j * 16, 3.2, 0, Math.PI * 2); x.fill();
    }
    const t = new THREE.CanvasTexture(c);
    t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(5, 3);
    return t;
  }

  const brushed = brushedTex();

  // ---------- マテリアル ----------
  const steel = new THREE.MeshStandardMaterial({ color: 0xffffff, map: brushed, metalness: 0.5, roughness: 0.36 });
  const steelBright = new THREE.MeshStandardMaterial({ color: 0xe8ecf0, metalness: 0.65, roughness: 0.22 });
  const steelDark = new THREE.MeshStandardMaterial({ color: 0xa9afb5, metalness: 0.65, roughness: 0.32 });
  const paint = new THREE.MeshPhysicalMaterial({
    color: 0x2f6450, map: paintTex(), metalness: 0.1, roughness: 0.32, clearcoat: 1.0, clearcoatRoughness: 0.12
  });
  const rubber = new THREE.MeshStandardMaterial({ color: 0x1d1d1f, roughness: 0.92, metalness: 0 });
  const bakelite = new THREE.MeshPhysicalMaterial({ color: 0x151515, roughness: 0.38, metalness: 0, clearcoat: 0.6, clearcoatRoughness: 0.25 });
  const darkPanel = new THREE.MeshPhysicalMaterial({ color: 0x1c2124, roughness: 0.25, metalness: 0.2, clearcoat: 0.8 });
  const trayInside = new THREE.MeshStandardMaterial({ color: 0x2a2d30, roughness: 0.55, metalness: 0.3 });
  const ceramic = new THREE.MeshPhysicalMaterial({ color: 0xfbfaf6, roughness: 0.25, metalness: 0, clearcoat: 0.7, clearcoatRoughness: 0.1 });
  const glass = new THREE.MeshPhysicalMaterial({ color: 0xffffff, roughness: 0.05, metalness: 0, transparent: true, opacity: 0.18 });
  const btnMat = new THREE.MeshStandardMaterial({ color: 0xdfe3e6, metalness: 0.5, roughness: 0.3 });
  const ledBlue = new THREE.MeshStandardMaterial({ color: 0x9fd8ff, emissive: 0x2d9cff, emissiveIntensity: 1.2, roughness: 0.3 });
  const ledOff = new THREE.MeshStandardMaterial({ color: 0x3a4a55, emissive: 0x0a1a24, emissiveIntensity: 0.5, roughness: 0.3 });
  const ledAmber = new THREE.MeshStandardMaterial({ color: 0xffc070, emissive: 0xff8a1a, emissiveIntensity: 1.4, roughness: 0.3 });
  const brass = new THREE.MeshStandardMaterial({ color: 0xffffff, map: plateTex(512, 128, 'VERDE', 'CAFFÈ  ·  DUE GRUPPI'), metalness: 0.5, roughness: 0.35 });
  const badge = new THREE.MeshStandardMaterial({ color: 0xffffff, map: plateTex(256, 128, 'V', null), metalness: 0.5, roughness: 0.35 });
  const perf = new THREE.MeshStandardMaterial({ color: 0xffffff, map: perfTex(), metalness: 0.5, roughness: 0.36 });

  // ---------- 道具 ----------
  function add(geo, mat, x, y, z) {
    const m = new THREE.Mesh(geo, mat);
    m.position.set(x || 0, y || 0, z || 0);
    m.castShadow = true; m.receiveShadow = true;
    g.add(m); return m;
  }
  // 中心ではなく min/max で置く箱
  function boxMM(x0, y0, z0, x1, y1, z1, mat) {
    return add(new THREE.BoxGeometry(x1 - x0, y1 - y0, z1 - z0), mat, (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2);
  }
  const UP = new THREE.Vector3(0, 1, 0);
  function alignY(m, dir) { m.quaternion.setFromUnitVectors(UP, dir.clone().normalize()); }
  // 前向き(+Z軸)の円柱
  function cylZ(r1, r2, len, mat, x, y, z, seg) {
    const m = add(new THREE.CylinderGeometry(r1, r2, len, seg || 24), mat, x, y, z);
    m.rotation.x = Math.PI / 2; return m;
  }

  // 主要な高さ
  const FOOT = 3, BASE = 6, WORK_TOP = 27, TOP = 44, FRONT = 12;

  // ---------- 脚(ゴム)と台座 ----------
  [[-33, -23], [33, -23], [-33, 16], [33, 16]].forEach(function (p) {
    add(new THREE.CylinderGeometry(2.3, 2.6, FOOT, 20), rubber, p[0], FOOT / 2, p[1]);
  });
  boxMM(-37.5, FOOT, -27.5, 37.5, BASE, 20, steel);

  // ---------- 本体 ----------
  // 箱の面順: +X, -X, +Y, -Y, +Z, -Z
  // 後ろの胴(側面・背面=塗装、天面・前面=ステンレス)
  add(new THREE.BoxGeometry(75, TOP - BASE, 27.5), [paint, paint, steel, steel, steel, paint], 0, (BASE + TOP) / 2, -13.75);
  // 左右の柱(作業スペースの両脇)
  [-1, 1].forEach(function (s) {
    const mats = s > 0 ? [paint, steel, paint, paint, paint, paint] : [steel, paint, paint, paint, paint, paint];
    add(new THREE.BoxGeometry(6.5, WORK_TOP - BASE, FRONT), mats, s * 34.25, (BASE + WORK_TOP) / 2, FRONT / 2);
  });
  // 上の張り出し(正面パネル=ステンレス、側面=塗装)
  add(new THREE.BoxGeometry(75, TOP - WORK_TOP, FRONT), [paint, paint, steel, steel, steel, paint], 0, (WORK_TOP + TOP) / 2, FRONT / 2);
  // 正面パネルの上下の飾り縁
  boxMM(-37.5, TOP - 0.9, FRONT - 0.2, 37.5, TOP + 0.1, FRONT + 0.5, steelBright);
  boxMM(-37.5, WORK_TOP - 0.1, FRONT - 0.2, 37.5, WORK_TOP + 0.8, FRONT + 0.5, steelBright);
  // 側面の細い飾り線と楕円の銘板
  [-1, 1].forEach(function (s) {
    boxMM(s * 37.4 - 0.12, 39.6, -27.3, s * 37.4 + 0.12, 40.2, FRONT - 0.3, steelBright);
    boxMM(s * 37.4 - 0.12, 9.2, -27.3, s * 37.4 + 0.12, 9.8, FRONT - 0.3, steelBright);
    const b = add(new THREE.CircleGeometry(3.2, 32), badge, s * 37.52, 25, -8);
    b.scale.set(1.5, 1, 1); b.rotation.y = s * Math.PI / 2;
  });
  // 正面の銘板
  add(new THREE.BoxGeometry(16, 3.4, 0.3), [steelDark, steelDark, steelDark, steelDark, brass, steelDark], 0, 41.1, FRONT + 0.15);

  // ---------- カップウォーマー(天面) ----------
  boxMM(-35, TOP, -26, 35, TOP + 0.3, 10, perf);
  // 手すり(4本の棒+支柱)
  const RY = TOP + 2.4;
  [[-35, -26, 35, -26], [-35, 10, 35, 10], [-35, -26, -35, 10], [35, -26, 35, 10]].forEach(function (r) {
    const dx = r[2] - r[0], dz = r[3] - r[1], len = Math.hypot(dx, dz);
    const m = add(new THREE.CylinderGeometry(0.45, 0.45, len, 12), steelBright, (r[0] + r[2]) / 2, RY, (r[1] + r[3]) / 2);
    alignY(m, new THREE.Vector3(dx, 0, dz));
  });
  [[-35, -26], [35, -26], [-35, 10], [35, 10]].forEach(function (p) {
    add(new THREE.CylinderGeometry(0.55, 0.55, 2.4, 10), steelBright, p[0], TOP + 1.2, p[1]);
  });
  // 白いカップ(LatheGeometry)
  const cupGeo = new THREE.LatheGeometry([
    new THREE.Vector2(0, 0), new THREE.Vector2(2.0, 0), new THREE.Vector2(2.2, 0.3), new THREE.Vector2(2.5, 1.8),
    new THREE.Vector2(3.0, 4.2), new THREE.Vector2(3.25, 5.4), new THREE.Vector2(3.0, 5.4), new THREE.Vector2(2.75, 4.3),
    new THREE.Vector2(2.25, 1.9), new THREE.Vector2(1.9, 0.7), new THREE.Vector2(0, 0.7)
  ], 28);
  const handleGeo = new THREE.TorusGeometry(1.2, 0.32, 8, 16, Math.PI);
  function cup(x, y, z, inverted, turn) {
    const c = new THREE.Group();
    const body = new THREE.Mesh(cupGeo, ceramic);
    const h = new THREE.Mesh(handleGeo, ceramic);
    h.rotation.z = -Math.PI / 2; h.position.set(2.75, 3.0, 0);
    [body, h].forEach(function (m) { m.castShadow = m.receiveShadow = true; c.add(m); });
    if (inverted) { c.rotation.x = Math.PI; c.position.set(x, y + 5.4, z); } else c.position.set(x, y, z);
    c.rotation.y = turn || 0;
    g.add(c); return c;
  }
  const cupY = TOP + 0.3;
  cup(-26, cupY, -18, true, 0.3); cup(-18, cupY, -18, true, 1.2); cup(-10, cupY, -18, true, 2.0);
  cup(-22, cupY, -8, true, 2.6); cup(14, cupY, -16, false, -0.6); cup(23, cupY, -12, true, 0.9);

  // ---------- 正面パネルの部品 ----------
  // 圧力計2つ(ボイラー圧・抽出圧)
  [[-6.5, 'CALDAIA', 3, 1.2, 2], [6.5, 'POMPA', 16, 9, 12]].forEach(function (d) {
    const x = d[0], y = 35.2;
    cylZ(4.3, 4.3, 1.2, steelBright, x, y, FRONT + 0.6, 32);
    const face = add(new THREE.CircleGeometry(3.6, 40), new THREE.MeshStandardMaterial({
      map: dialTex(d[2], d[2] > 5 ? 4 : 1, d[1], d[3], d[4]), roughness: 0.5
    }), x, y, FRONT + 1.22);
    face.castShadow = false;
    const gl = add(new THREE.CircleGeometry(3.7, 40), glass, x, y, FRONT + 1.4);
    gl.castShadow = false;
  });
  // グループごとのボタン盤(4ボタン+ランプ)
  [-17, 17].forEach(function (gx, gi) {
    add(new THREE.BoxGeometry(10, 3.6, 0.4), darkPanel, gx, 36.2, FRONT + 0.2);
    for (let i = 0; i < 4; i++) {
      const lit = (gi === 0 && i === 1) || (gi === 1 && i === 3);
      cylZ(0.85, 0.85, 0.6, lit ? ledBlue : btnMat, gx - 3.6 + i * 2.4, 35.9, FRONT + 0.6, 16);
    }
    add(new THREE.SphereGeometry(0.35, 10, 8), gi === 0 ? ledBlue : ledOff, gx + 4.2, 37.5, FRONT + 0.45);
  });
  // 電源ランプとメインスイッチ(右の柱)
  add(new THREE.SphereGeometry(0.75, 14, 10), ledAmber, 34.25, 22, FRONT + 0.2);
  const sw = cylZ(1.4, 1.4, 0.8, steelBright, 34.25, 17.5, FRONT + 0.4, 20);
  boxMM(33.85, 16.2, FRONT + 0.6, 34.65, 18.8, FRONT + 1.5, bakelite);

  // 黒いノブ(スチーム2つ+お湯1つ)
  const knobGeo = new THREE.LatheGeometry([
    new THREE.Vector2(0, 0), new THREE.Vector2(1.9, 0), new THREE.Vector2(2.1, 0.6), new THREE.Vector2(2.0, 2.0),
    new THREE.Vector2(1.6, 2.6), new THREE.Vector2(0, 2.8)
  ], 20);
  function knob(x, y, sc) {
    cylZ(0.6, 0.6, 1.2, steelBright, x, y, FRONT + 0.6, 12);
    const k = add(knobGeo, bakelite, x, y, FRONT + 1.1);
    k.rotation.x = Math.PI / 2; k.scale.setScalar(sc || 1);
  }
  knob(-28, 35.2); knob(28, 35.2); knob(0, 30.5, 0.75);

  // ---------- グループヘッドとポルタフィルター ----------
  const basketGeo = new THREE.LatheGeometry([
    new THREE.Vector2(0, 0), new THREE.Vector2(3.6, 0), new THREE.Vector2(4.2, 0.6), new THREE.Vector2(4.6, 3.0),
    new THREE.Vector2(4.7, 4.0), new THREE.Vector2(0, 4.0)
  ], 28);
  const GZ = 6;
  [-17, 17].forEach(function (gx) {
    add(new THREE.CylinderGeometry(6.2, 6.2, 0.8, 32), steelBright, gx, WORK_TOP - 0.4, GZ);
    add(new THREE.CylinderGeometry(5.2, 5.4, 3.0, 32), steel, gx, WORK_TOP - 2.3, GZ);
    // ポルタフィルター
    add(basketGeo, steelDark, gx, 19.5, GZ);
    // 注ぎ口(2本)
    add(new THREE.CylinderGeometry(0.9, 0.9, 1.0, 14), steelDark, gx, 19.0, GZ);
    [-1, 1].forEach(function (s) {
      const sp = add(new THREE.CylinderGeometry(0.35, 0.45, 1.8, 10), steelDark, gx + s * 0.9, 17.9, GZ);
      sp.rotation.z = s * 0.35;
    });
    // 持ち手(金属の首+黒い握り)
    const dir = new THREE.Vector3(0, -0.12, 1).normalize();
    const p0 = new THREE.Vector3(gx, 21.4, GZ + 4.4);
    const neck = add(new THREE.CylinderGeometry(0.9, 1.1, 3.2, 16), steelDark);
    neck.position.copy(p0.clone().addScaledVector(dir, 1.6)); alignY(neck, dir);
    const grip = add(new THREE.CylinderGeometry(1.65, 1.25, 13.0, 20), bakelite);
    grip.position.copy(p0.clone().addScaledVector(dir, 3.2 + 6.5)); alignY(grip, dir);
    const cap = add(new THREE.SphereGeometry(1.65, 18, 12), bakelite);
    cap.position.copy(p0.clone().addScaledVector(dir, 3.2 + 13.0)); cap.scale.set(1, 1, 0.6);
    cap.quaternion.copy(grip.quaternion); cap.rotateX(Math.PI / 2);
  });

  // ---------- スチームワンド(先が細く曲がる) ----------
  [-1, 1].forEach(function (s) {
    const x0 = s * 28;
    add(new THREE.SphereGeometry(1.1, 16, 12), steelBright, x0, WORK_TOP - 0.6, 8);
    const curve = new THREE.CatmullRomCurve3([
      new THREE.Vector3(x0, WORK_TOP - 0.6, 8),
      new THREE.Vector3(x0, WORK_TOP - 3.5, 8.8),
      new THREE.Vector3(x0 + s * 0.8, 20, 11.0),
      new THREE.Vector3(x0 + s * 1.8, 15.5, 13.6),
      new THREE.Vector3(x0 + s * 2.3, 13.6, 14.6)
    ]);
    add(new THREE.TubeGeometry(curve, 40, 0.55, 12, false), steelBright);
    const tip = new THREE.CatmullRomCurve3([
      new THREE.Vector3(x0 + s * 2.3, 13.6, 14.6),
      new THREE.Vector3(x0 + s * 2.45, 12.6, 14.95),
      new THREE.Vector3(x0 + s * 2.4, 11.8, 15.4)
    ]);
    add(new THREE.TubeGeometry(tip, 12, 0.32, 10, false), steelBright);
    add(new THREE.SphereGeometry(0.36, 10, 8), steelDark, x0 + s * 2.4, 11.8, 15.4);
  });

  // ---------- ホットウォーターの出口 ----------
  add(new THREE.CylinderGeometry(1.0, 1.0, 1.0, 14), steelBright, 0, WORK_TOP - 0.5, 7);
  const hw = new THREE.CatmullRomCurve3([
    new THREE.Vector3(0, WORK_TOP - 0.8, 7), new THREE.Vector3(0, 24.0, 8.2), new THREE.Vector3(0, 22.4, 10.2)
  ]);
  add(new THREE.TubeGeometry(hw, 16, 0.55, 12, false), steelBright);
  add(new THREE.CylinderGeometry(0.75, 0.6, 1.6, 12), steelDark, 0, 21.8, 10.4);

  // ---------- ドリップトレイとグレーチング ----------
  add(new THREE.BoxGeometry(62, 3.6, 20), [steel, steel, trayInside, steel, steel, steel], 0, BASE + 1.8, 10);
  boxMM(-31, BASE, 19.6, 31, BASE + 4.6, 20.4, steelBright); // 前の縁
  const GT = BASE + 3.6; // グレーチングの下面
  const barGeo = new THREE.BoxGeometry(60.4, 0.8, 0.45); barGeo.translate(0, GT + 0.4, 10); // 包絡箱を実位置に置く(Box3 が instance を見ないため)
  const bars = new THREE.InstancedMesh(barGeo, steelBright, 13);
  const mtx = new THREE.Matrix4();
  for (let i = 0; i < 13; i++) { mtx.makeTranslation(0, 0, 1.0 + i * 1.5 - 10); bars.setMatrixAt(i, mtx); }
  bars.castShadow = true; bars.receiveShadow = true; g.add(bars);
  [-1, 1].forEach(function (s) { boxMM(s * 30.6 - 0.4, GT, 0.3, s * 30.6 + 0.4, GT + 0.8, 19.6, steelBright); });

  // トレイの上のエスプレッソカップ(左グループの下)
  add(new THREE.CylinderGeometry(4.6, 3.4, 0.6, 28), ceramic, -17, GT + 1.1, GZ);
  cup(-17, GT + 1.4, GZ, false, -0.4).scale.setScalar(0.85);

  // ---------- 当たり判定 ----------
  g.updateMatrixWorld(true);
  const bb = new THREE.Box3().setFromObject(g);
  g.userData.colliders = [[bb.min.x, bb.min.y, bb.min.z, bb.max.x, bb.max.y, bb.max.z].map(function (v) { return Math.round(v * 10) / 10; })];
  return g;
};
