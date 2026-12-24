// 丸い大理石天板のカフェテーブル(1=1cm・原点=足元中心・底面 y=0・正面 +Z)
// 直径 60cm・高さ 72cm。白大理石の天板(灰色の筋・面取り)、黒い鋳鉄の1本脚、三つ又の足(渦巻き)、天板下の支え。
window.MODELS = window.MODELS || {};
window.MODELS.cafe_table = function () {
  const g = new THREE.Group();

  // ---- 乱数(毎回同じ見た目) ----
  let seed = 20261224;
  const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };

  // ---- 大理石の天板(上面)。円盤に貼るので 1024 四方の中の内接円が天板 ----
  function makeMarbleTop() {
    const S = 1024;
    const c = document.createElement('canvas'); c.width = c.height = S;
    const x = c.getContext('2d');
    x.fillStyle = '#eef0f2'; x.fillRect(0, 0, S, S);
    // 雲のようなムラ(灰・ほんのり暖色)
    for (let i = 0; i < 70; i++) {
      const px = rnd() * S, py = rnd() * S, r = 80 + rnd() * 240;
      const warm = rnd() < 0.12;
      const gr = x.createRadialGradient(px, py, 0, px, py, r);
      const col = warm ? '236,226,208' : '178,180,188';
      gr.addColorStop(0, 'rgba(' + col + ',' + (0.07 + rnd() * 0.09) + ')');
      gr.addColorStop(1, 'rgba(' + col + ',0)');
      x.fillStyle = gr; x.fillRect(px - r, py - r, r * 2, r * 2);
    }
    // 筋(ランダムウォーク+枝分かれ。太い芯・ぼやけた縁)
    x.lineCap = 'round'; x.lineJoin = 'round';
    function vein(px, py, ang, steps, w, depth) {
      let cx = px, cy = py, a = ang;
      for (let i = 0; i < steps; i++) {
        a += (rnd() - 0.5) * 0.42;
        const nx = cx + Math.cos(a) * 6, ny = cy + Math.sin(a) * 6;
        const taper = 0.55 + 0.45 * Math.sin(i / steps * Math.PI);
        const ww = w * taper;
        x.beginPath(); x.moveTo(cx, cy); x.lineTo(nx, ny);
        x.strokeStyle = 'rgba(165,166,175,0.07)'; x.lineWidth = ww * 7; x.stroke();
        x.strokeStyle = 'rgba(140,142,152,0.16)'; x.lineWidth = ww * 2.8; x.stroke();
        x.strokeStyle = 'rgba(92,96,108,0.40)'; x.lineWidth = Math.max(0.6, ww); x.stroke();
        if (depth < 3 && rnd() < 0.03) {
          vein(nx, ny, a + (rnd() < 0.5 ? -1 : 1) * (0.5 + rnd() * 0.6), Math.floor(steps * (0.18 + rnd() * 0.3)), w * 0.55, depth + 1);
        }
        cx = nx; cy = ny;
      }
    }
    // 主筋(だいたい右下がりの斜め)
    for (let i = 0; i < 6; i++) {
      const sx = rnd() * S * 0.5 - S * 0.1, sy = -20 + rnd() * 120 + i * 170;
      vein(sx, sy, 0.75 + (rnd() - 0.5) * 0.7, 190 + Math.floor(rnd() * 80), 1.5 + rnd() * 1.5, 0);
    }
    // 髪の毛のような細い筋
    for (let i = 0; i < 40; i++) {
      let cx = rnd() * S, cy = rnd() * S, a = 0.8 + (rnd() - 0.5) * 1.2;
      x.strokeStyle = 'rgba(110,112,122,' + (0.1 + rnd() * 0.15) + ')'; x.lineWidth = 0.6 + rnd() * 0.5;
      x.beginPath(); x.moveTo(cx, cy);
      const n = 12 + Math.floor(rnd() * 20);
      for (let k = 0; k < n; k++) { a += (rnd() - 0.5) * 0.5; cx += Math.cos(a) * 7; cy += Math.sin(a) * 7; x.lineTo(cx, cy); }
      x.stroke();
    }
    // 細かい粒(結晶のきらめき・小さな斑点)
    for (let i = 0; i < 5000; i++) {
      const v = rnd() < 0.5 ? '120,122,130' : '255,255,255';
      x.fillStyle = 'rgba(' + v + ',' + (0.03 + rnd() * 0.08) + ')';
      const s = 0.8 + rnd() * 1.8; x.fillRect(rnd() * S, rnd() * S, s, s);
    }
    // 使い込みの汚れ(コーヒーカップの輪じみ・うっすら)
    x.strokeStyle = 'rgba(160,120,78,0.11)'; x.lineWidth = 4;
    x.beginPath(); x.arc(655, 360, 40, 0.3, 5.9); x.stroke();
    x.strokeStyle = 'rgba(160,120,78,0.06)'; x.lineWidth = 9;
    x.beginPath(); x.arc(655, 360, 36, 0.5, 5.2); x.stroke();
    x.strokeStyle = 'rgba(150,150,156,0.12)'; x.lineWidth = 1;
    for (let i = 0; i < 9; i++) { // 細かい擦り傷
      const sx = 300 + rnd() * 400, sy = 560 + rnd() * 280;
      x.beginPath(); x.moveTo(sx, sy); x.lineTo(sx + (rnd() - 0.5) * 70, sy + (rnd() - 0.5) * 30); x.stroke();
    }
    const t = new THREE.CanvasTexture(c);
    t.anisotropy = 4;
    return t;
  }

  // ---- 大理石の側面(細い帯。灰の縦筋) ----
  function makeMarbleSide() {
    const W = 1024, H = 32;
    const c = document.createElement('canvas'); c.width = W; c.height = H;
    const x = c.getContext('2d');
    x.fillStyle = '#e9ebed'; x.fillRect(0, 0, W, H);
    for (let i = 0; i < 90; i++) {
      const px = rnd() * W, w = 1 + rnd() * 5;
      x.fillStyle = 'rgba(' + (rnd() < 0.7 ? '120,122,132' : '230,220,200') + ',' + (0.05 + rnd() * 0.12) + ')';
      x.fillRect(px, 0, w, H);
    }
    for (let i = 0; i < 26; i++) {
      let px = rnd() * W;
      x.strokeStyle = 'rgba(95,97,107,' + (0.25 + rnd() * 0.35) + ')'; x.lineWidth = 0.8 + rnd() * 1.6;
      x.beginPath(); x.moveTo(px, 0);
      for (let y = 4; y <= H; y += 4) { px += (rnd() - 0.4) * 5; x.lineTo(px, y); }
      x.stroke();
    }
    for (let i = 0; i < 400; i++) {
      x.fillStyle = 'rgba(110,112,120,' + (0.04 + rnd() * 0.08) + ')';
      x.fillRect(rnd() * W, rnd() * H, 1.5, 1.5);
    }
    const t = new THREE.CanvasTexture(c);
    t.wrapS = THREE.RepeatWrapping;
    t.repeat.set(1, 1);
    return t;
  }

  // ---- 鋳鉄(黒。ざらつき・砂型の肌・縁の摩耗で少し明るい) ----
  function makeIron() {
    const S = 256;
    const c = document.createElement('canvas'); c.width = c.height = S;
    const x = c.getContext('2d');
    x.fillStyle = '#3b3b41'; x.fillRect(0, 0, S, S);
    for (let i = 0; i < 40; i++) {
      const px = rnd() * S, py = rnd() * S, r = 20 + rnd() * 60;
      const gr = x.createRadialGradient(px, py, 0, px, py, r);
      const light = rnd() < 0.5;
      gr.addColorStop(0, light ? 'rgba(95,95,104,0.20)' : 'rgba(10,10,14,0.25)');
      gr.addColorStop(1, 'rgba(0,0,0,0)');
      x.fillStyle = gr; x.fillRect(px - r, py - r, r * 2, r * 2);
    }
    for (let i = 0; i < 5500; i++) { // 鋳肌のざらざら
      const l = rnd() < 0.5;
      x.fillStyle = l ? 'rgba(120,120,130,' + (0.08 + rnd() * 0.18) + ')' : 'rgba(5,5,8,' + (0.15 + rnd() * 0.3) + ')';
      const s = 0.6 + rnd() * 1.6; x.fillRect(rnd() * S, rnd() * S, s, s);
    }
    for (let i = 0; i < 30; i++) { // 小さな巣(穴)と錆びの点
      const rust = rnd() < 0.3;
      x.fillStyle = rust ? 'rgba(110,64,38,0.30)' : 'rgba(0,0,0,0.5)';
      x.beginPath(); x.arc(rnd() * S, rnd() * S, 0.6 + rnd() * 1.4, 0, 6.28); x.fill();
    }
    for (let i = 0; i < 14; i++) { // 擦れた細い傷
      x.strokeStyle = 'rgba(150,150,160,' + (0.10 + rnd() * 0.12) + ')'; x.lineWidth = 0.7;
      const sx = rnd() * S, sy = rnd() * S;
      x.beginPath(); x.moveTo(sx, sy); x.lineTo(sx + (rnd() - 0.5) * 40, sy + (rnd() - 0.5) * 40); x.stroke();
    }
    const t = new THREE.CanvasTexture(c);
    t.wrapS = t.wrapT = THREE.RepeatWrapping;
    return t;
  }

  // ---- 材質 ----
  const topTex = makeMarbleTop();
  const marbleTop = new THREE.MeshStandardMaterial({ map: topTex, color: 0xffffff, roughness: 0.22, metalness: 0.0 });
  const marbleSide = new THREE.MeshStandardMaterial({ map: makeMarbleSide(), color: 0xffffff, roughness: 0.3, metalness: 0.0 });
  const ironTex = makeIron();
  const iron = new THREE.MeshStandardMaterial({ map: ironTex, color: 0xffffff, roughness: 0.4, metalness: 0.5 });

  function add(geo, mat, x, y, z) {
    const m = new THREE.Mesh(geo, mat);
    m.position.set(x || 0, y || 0, z || 0);
    m.castShadow = true; m.receiveShadow = true;
    g.add(m);
    return m;
  }

  // ---- 天板: 高さ 70〜72cm、直径 60cm。上下に 0.4cm の面取り ----
  const R = 30, CH = 0.4;
  // 下の面取り(下面は大理石の裏。下が少し小さい)
  add(new THREE.CylinderGeometry(R, R - CH, CH, 96, 1, false), [marbleSide, marbleTop, marbleTop], 0, 70 + CH / 2, 0);
  // 側面
  add(new THREE.CylinderGeometry(R, R, 2 - CH * 2, 96, 1, true), marbleSide, 0, 71, 0);
  // 上の面取り(上面は開けておき、円盤で蓋をする)
  add(new THREE.CylinderGeometry(R - CH, R, CH, 96, 1, true), marbleSide, 0, 72 - CH / 2, 0);
  // 上面の円盤(平面 UV なので筋が円盤に沿って一枚で続く)
  const topDisc = new THREE.CircleGeometry(R - CH, 96);
  topDisc.rotateX(-Math.PI / 2);
  add(topDisc, marbleTop, 0, 72.001, 0);

  // ---- 天板の受け皿(鋳鉄の円盤。縁が少し立ち上がる) ----
  const platePts = [
    [0, 67.2], [5, 67.2], [9.5, 67.8], [11.4, 68.6], [11.8, 69.4], [11.4, 69.7], [10.2, 69.7], [9.8, 70], [0, 70],
  ].map(p => new THREE.Vector2(p[0], p[1]));
  add(new THREE.LatheGeometry(platePts, 40), iron);

  // ---- 1本脚(ろくろ挽き風。裾が広く、玉と輪の飾り) ----
  const stemPts = [
    [0, 5], [4.2, 5], [4.8, 6.2], [4.2, 8], [3.0, 10.4], [2.2, 12.5], [1.7, 14.5], [1.5, 16],
    [1.5, 24], [2.3, 25], [2.6, 26.4], [2.3, 27.8], [1.5, 28.8], [1.4, 30],
    [1.4, 40], [2.1, 41], [2.1, 42], [1.4, 43], [1.3, 44],
    [1.3, 52], [1.8, 53], [2.5, 54.6], [2.9, 56.4], [2.5, 58.2], [1.8, 59.6], [1.4, 60.8],
    [1.4, 63], [2.3, 63.6], [2.3, 64.8], [3.4, 65.5], [3.4, 67.3], [0, 67.3],
  ].map(p => new THREE.Vector2(p[0], p[1]));
  add(new THREE.LatheGeometry(stemPts, 32), iron);

  // ---- 三つ又の足: 太い腕が弧を描いて床へ降り、先端が平らな渦巻き ----
  function legCurve() {
    const pts = [];
    // 付け根(脚の根元の中)から外へ。やや横に S 字
    const arm = [
      [0, 10.5, 0], [2.6, 9.4, 0.2], [6, 7.4, 0.9], [10, 4.8, 1.8], [14, 2.8, 2.6], [18, 1.6, 2.9], [21.5, 1.1, 2.4],
    ];
    arm.forEach(p => pts.push(new THREE.Vector3(p[0], p[1], p[2])));
    // 渦巻き(床の上で内側へ巻く)。入る向きは +X に合わせる
    const r0 = 5.4, r1 = 1.3, turns = 1.25, cx = 21.5, cz = 2.4 + r0;
    const n = 26;
    for (let i = 1; i <= n; i++) {
      const t = i / n;
      const th = -Math.PI / 2 + t * turns * Math.PI * 2;
      const r = r0 + (r1 - r0) * Math.pow(t, 0.9);
      pts.push(new THREE.Vector3(cx + Math.cos(th) * r, 1.1, cz + Math.sin(th) * r));
    }
    return new THREE.CatmullRomCurve3(pts, false, 'centripetal');
  }
  const lc = legCurve();
  for (let k = 0; k < 3; k++) {
    const m = add(new THREE.TubeGeometry(lc, 150, 1.1, 10, false), iron);
    m.rotation.y = k * Math.PI * 2 / 3 + Math.PI / 6; // 1本が +Z 側の手前寄りに来る(正面から見て左右対称に近い)
  }
  // 巻きの終わりに小さな玉(渦の芯)
  const endP = lc.getPoint(1);
  for (let k = 0; k < 3; k++) {
    const a = k * Math.PI * 2 / 3 + Math.PI / 6;
    const cs = Math.cos(a), sn = Math.sin(a);
    // rotation.y = a は (x,z) → (x cos a + z sin a, -x sin a + z cos a)
    const wx = endP.x * cs + endP.z * sn, wz = -endP.x * sn + endP.z * cs;
    add(new THREE.SphereGeometry(1.6, 14, 10), iron, wx, 1.6, wz);
  }

  // ---- 天板下の支え(細い S 字の腕が脚の上と受け皿をつなぐ) ----
  const brace = new THREE.CatmullRomCurve3([
    new THREE.Vector3(1.2, 50.5, 0), new THREE.Vector3(3.6, 54, 0.5), new THREE.Vector3(5.2, 59, -0.4),
    new THREE.Vector3(7.8, 64, 0.3), new THREE.Vector3(10.2, 67.2, 0),
  ], false, 'centripetal');
  for (let k = 0; k < 3; k++) {
    const m = add(new THREE.TubeGeometry(brace, 30, 0.55, 8, false), iron);
    m.rotation.y = k * Math.PI * 2 / 3 + Math.PI / 6 + Math.PI / 3;
  }

  // ---- 当たり判定(ざっくり) ----
  g.userData.colliders = [
    [-30, 70, -30, 30, 72, 30],
    [-3, 0, -3, 3, 70, 3],
    [-27, 0, -27, 27, 6, 27],
  ];
  return g;
};
