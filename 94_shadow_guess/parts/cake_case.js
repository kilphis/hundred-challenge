// ケーキのショーケース(卓上ガラスケース。幅80 x 奥行45 x 高さ55 cm)
// 1 = 1cm / 原点 = 台座底面の中心(y=0) / +Z が正面(ガラスの前面) / 背面は引き違い戸
// 中身: 上段 = いちごのショートケーキ・チーズケーキ(ケーキスタンド)、下段 = フルーツタルト・ロールケーキ(切り分け2つ)
window.MODELS = window.MODELS || {};
window.MODELS.cake_case = function () {
  const group = new THREE.Group();
  group.name = 'cake_case';

  // ---------- 共通 ----------
  function rnd(seed) { let s = seed; return function () { s = (s * 16807) % 2147483647; return (s - 1) / 2147483646; }; }
  function canvas(w, h) { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; }
  function tex(c, rx, ry) {
    const t = new THREE.CanvasTexture(c); t.anisotropy = 4;
    if (rx) { t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(rx, ry); }
    return t;
  }
  function shade(m) { m.castShadow = true; m.receiveShadow = true; return m; }
  const V2 = (x, y) => new THREE.Vector2(x, y);
  function put(par, m, x, y, z) { shade(m); m.position.set(x, y, z); par.add(m); return m; }
  function box(par, w, h, d, mat, x, y, z) { return put(par, new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat), x, y, z); }
  function speck(g, W, H, r, n, cols, r0, r1, a0, a1) {
    for (let i = 0; i < n; i++) {
      g.fillStyle = cols[(r() * cols.length) | 0];
      g.globalAlpha = a0 + r() * (a1 - a0);
      g.beginPath(); g.arc(r() * W, r() * H, r0 + r() * (r1 - r0), 0, Math.PI * 2); g.fill();
    }
    g.globalAlpha = 1;
  }
  // 食べ物・皿の材質。ケース内の照明の回り込みとして、貼った絵をうっすら自己発光させる
  function food(map, o) {
    o = o || {};
    return new THREE.MeshPhysicalMaterial({
      color: o.color !== undefined ? o.color : 0xffffff, map: map || null, roughness: o.rough !== undefined ? o.rough : 0.6, metalness: 0,
      emissive: 0x303030, emissiveMap: map || null, clearcoat: o.coat || 0, clearcoatRoughness: 0.25,
      bumpMap: o.bump || null, bumpScale: o.bumpScale || 1
    });
  }
  // 点列(半径, 高さ)から回転体
  function lathe(pts, seg) { return new THREE.LatheGeometry(pts.map(function (p) { return V2(p[0], p[1]); }), seg || 48); }
  // InstancedMesh(同じ形の数を 1 メッシュにまとめる)
  function inst(geo, mat, list) {
    const m = new THREE.InstancedMesh(geo, mat, list.length), d = new THREE.Object3D();
    list.forEach(function (it, i) {
      d.position.set(it.p[0], it.p[1], it.p[2]);
      d.rotation.set(it.r ? it.r[0] : 0, it.r ? it.r[1] : 0, it.r ? it.r[2] : 0);
      const s = it.s === undefined ? 1 : it.s;
      if (typeof s === 'number') d.scale.set(s, s, s); else d.scale.set(s[0], s[1], s[2]);
      d.updateMatrix(); m.setMatrixAt(i, d.matrix);
    });
    m.instanceMatrix.needsUpdate = true; m.frustumCulled = false;
    return shade(m);
  }

  // ---------- テクスチャ ----------
  // 木目(くるみ材)
  function woodTex(base, dark, seed, W, H) {
    const c = canvas(W || 512, H || 256), g = c.getContext('2d'), r = rnd(seed); W = c.width; H = c.height;
    g.fillStyle = base; g.fillRect(0, 0, W, H);
    for (let i = 0; i < 70; i++) { // 幅広の色ムラ
      g.fillStyle = dark; g.globalAlpha = 0.04 + r() * 0.07;
      g.fillRect(0, r() * H, W, 4 + r() * 22);
    }
    for (let i = 0; i < 190; i++) { // 木目の筋
      g.strokeStyle = dark; g.globalAlpha = 0.07 + r() * 0.2; g.lineWidth = 0.5 + r() * 1.9;
      const y0 = r() * H, amp = 1 + r() * 5, f = 0.004 + r() * 0.012, ph = r() * 6.28;
      g.beginPath();
      for (let x = 0; x <= W; x += 8) { const y = y0 + Math.sin(x * f + ph) * amp; if (x === 0) g.moveTo(x, y); else g.lineTo(x, y); }
      g.stroke();
    }
    // 節(同心の楕円)
    const kx = W * (0.25 + r() * 0.5), ky = H * (0.3 + r() * 0.4);
    for (let k = 1; k < 9; k++) {
      g.strokeStyle = dark; g.globalAlpha = 0.14; g.lineWidth = 1;
      g.beginPath(); g.ellipse(kx, ky, 5 + k * 9, 2 + k * 2.4, 0, 0, Math.PI * 2); g.stroke();
    }
    g.globalAlpha = 1;
    return tex(c);
  }
  // 布(麻のテーブルクロス): 縦横の糸
  function linenTex() {
    const c = canvas(256, 256), g = c.getContext('2d'), r = rnd(11);
    g.fillStyle = '#efe5d0'; g.fillRect(0, 0, 256, 256);
    for (let i = 0; i < 256; i += 2) {
      g.fillStyle = r() < 0.5 ? '#d9cdb2' : '#fbf5e6'; g.globalAlpha = 0.35 + r() * 0.35;
      g.fillRect(0, i, 256, 1);
      g.fillStyle = r() < 0.5 ? '#d9cdb2' : '#fbf5e6'; g.globalAlpha = 0.35 + r() * 0.35;
      g.fillRect(i, 0, 1, 256);
    }
    g.globalAlpha = 1;
    for (let i = 0; i < 30; i++) { // ところどころの太い節糸
      g.fillStyle = '#c9b996'; g.globalAlpha = 0.25;
      if (r() < 0.5) g.fillRect(r() * 256, 0, 1.5, 256); else g.fillRect(0, r() * 256, 256, 1.5);
    }
    g.globalAlpha = 1;
    return tex(c, 14, 7);
  }
  // 大理石(白)
  function marbleTex() {
    const c = canvas(512, 256), g = c.getContext('2d'), r = rnd(5);
    g.fillStyle = '#f3f1ec'; g.fillRect(0, 0, 512, 256);
    speck(g, 512, 256, r, 120, ['#e4e1da', '#fbfaf7', '#d9d6cf'], 8, 36, 0.06, 0.16);
    for (let v = 0; v < 9; v++) {
      g.strokeStyle = v < 3 ? '#8d8c88' : '#b6b4ae'; g.globalAlpha = v < 3 ? 0.35 : 0.22; g.lineWidth = v < 3 ? 2.2 : 0.9;
      let x = r() * 512, y = r() * 256; g.beginPath(); g.moveTo(x, y);
      for (let s = 0; s < 14; s++) { x += 14 + r() * 26; y += (r() - 0.5) * 36; g.lineTo(x, y); }
      g.stroke();
    }
    g.globalAlpha = 1;
    return tex(c);
  }
  // ガラス: alphaMap(白いほど不透明)。指紋・拭き跡・斜めの映り込み
  function glassAlpha(seed) {
    const c = canvas(512, 512), g = c.getContext('2d'), r = rnd(seed);
    g.fillStyle = '#c4c4c4'; g.fillRect(0, 0, 512, 512);
    for (let i = 0; i < 26; i++) { // 拭き跡
      g.strokeStyle = r() < 0.5 ? '#9c9c9c' : '#e2e2e2'; g.globalAlpha = 0.2 + r() * 0.25; g.lineWidth = 6 + r() * 24;
      g.beginPath(); const x = r() * 512, y = r() * 512; g.moveTo(x, y); g.bezierCurveTo(x + 60, y + 30, x + 120, y - 20, x + 180 + r() * 100, y + 20); g.stroke();
    }
    g.globalAlpha = 1;
    for (let i = 0; i < 5; i++) { // 指の跡
      const x = r() * 512, y = r() * 512;
      for (let k = 0; k < 4; k++) { g.fillStyle = '#8c8c8c'; g.globalAlpha = 0.2; g.beginPath(); g.ellipse(x + k * 11, y, 4.5, 8, 0.2, 0, Math.PI * 2); g.fill(); }
    }
    g.globalAlpha = 1;
    const lg = g.createLinearGradient(0, 0, 512, 512); // 斜めの映り込み
    lg.addColorStop(0.28, 'rgba(255,255,255,0)'); lg.addColorStop(0.36, 'rgba(255,255,255,0.95)'); lg.addColorStop(0.4, 'rgba(255,255,255,0.1)');
    lg.addColorStop(0.5, 'rgba(255,255,255,0.7)'); lg.addColorStop(0.55, 'rgba(255,255,255,0)');
    g.fillStyle = lg; g.fillRect(0, 0, 512, 512);
    g.globalAlpha = 1;
    return tex(c);
  }
  // 値札
  function tagTex(l1, l2) {
    const c = canvas(256, 128), g = c.getContext('2d');
    g.fillStyle = '#fbf6ea'; g.fillRect(0, 0, 256, 128);
    g.strokeStyle = '#b08a4a'; g.lineWidth = 5; g.strokeRect(6, 6, 244, 116);
    g.fillStyle = '#3a2a1c'; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.font = 'bold 40px sans-serif'; g.fillText(l1, 128, 48);
    g.font = '36px sans-serif'; g.fillText(l2, 128, 96);
    return tex(c);
  }
  // 真鍮の銘板
  function plateTex() {
    const c = canvas(512, 64), g = c.getContext('2d'), r = rnd(2);
    g.fillStyle = '#d9b76a'; g.fillRect(0, 0, 512, 64);
    for (let i = 0; i < 80; i++) { g.fillStyle = r() < 0.5 ? '#c3a050' : '#ead08c'; g.globalAlpha = 0.25; g.fillRect(0, r() * 64, 512, 1); }
    g.globalAlpha = 1;
    g.fillStyle = '#5a4118'; g.textAlign = 'center'; g.textBaseline = 'middle'; g.font = 'bold 34px serif';
    g.fillText('P A T I S S E R I E', 256, 34);
    return tex(c);
  }

  // ---------- 食べ物のテクスチャ ----------
  // ショートケーキの側面(下 v=0 → 上): スポンジ/クリーム+いちごの断面 を3段、薄くクリームを塗った「半ネイキッド」
  function shortcakeSide() {
    const W = 512, H = 512, c = canvas(W, H), g = c.getContext('2d'), r = rnd(21);
    const layers = [['s', 0.0, 0.27], ['c', 0.27, 0.35], ['s', 0.35, 0.62], ['c', 0.62, 0.70], ['s', 0.70, 1.0]];
    layers.forEach(function (L) {
      const y0 = (1 - L[2]) * H, y1 = (1 - L[1]) * H;
      g.fillStyle = L[0] === 's' ? '#f0d388' : '#fffaf0'; g.fillRect(0, y0, W, y1 - y0);
    });
    speck(g, W, H, r, 1500, ['#e2bb62', '#f7e3a4', '#d9ae52'], 0.8, 2.6, 0.3, 0.7); // スポンジの気泡
    [[0.27, 0.35], [0.62, 0.70]].forEach(function (L) { // クリーム層の中のいちご断面
      const y = (1 - (L[0] + L[1]) / 2) * H;
      for (let x = 12; x < W; x += 30 + r() * 12) {
        g.fillStyle = '#d4202c'; g.beginPath(); g.ellipse(x, y, 13, 11, 0, 0, Math.PI * 2); g.fill();
        g.fillStyle = '#f58f9a'; g.beginPath(); g.ellipse(x, y, 7, 6, 0, 0, Math.PI * 2); g.fill();
      }
    });
    g.fillStyle = '#fffaf0'; g.globalAlpha = 0.58; g.fillRect(0, 0, W, H); g.globalAlpha = 1; // 薄塗りのクリーム
    for (let i = 0; i < 70; i++) { // パレットナイフの跡
      g.fillStyle = r() < 0.6 ? '#fffdf6' : '#f2e8d0'; g.globalAlpha = 0.5;
      g.fillRect(r() * W, 0, 4 + r() * 10, H);
    }
    g.globalAlpha = 1;
    return tex(c);
  }
  // ショートケーキの上面: クリーム(渦)
  function creamTop(seed) {
    const c = canvas(256, 256), g = c.getContext('2d'), r = rnd(seed);
    g.fillStyle = '#fffaf0'; g.fillRect(0, 0, 256, 256);
    for (let k = 0; k < 14; k++) {
      g.strokeStyle = r() < 0.5 ? '#f1e6cd' : '#ffffff'; g.globalAlpha = 0.5; g.lineWidth = 6 + r() * 6;
      g.beginPath(); g.arc(128, 128, 10 + k * 8.5, 0, Math.PI * 2); g.stroke();
    }
    g.globalAlpha = 1;
    speck(g, 256, 256, r, 120, ['#efe3c8'], 1, 3, 0.2, 0.4);
    return tex(c);
  }
  // チーズケーキの側面(下の約 22% がグラハムクラスト)
  function cheeseSide() {
    const W = 512, H = 256, c = canvas(W, H), g = c.getContext('2d'), r = rnd(31);
    g.fillStyle = '#f6e2a0'; g.fillRect(0, 0, W, H * 0.78);
    const lg = g.createLinearGradient(0, 0, 0, H * 0.18); lg.addColorStop(0, '#e6b862'); lg.addColorStop(1, 'rgba(246,226,160,0)'); // 焼き色
    g.fillStyle = lg; g.fillRect(0, 0, W, H * 0.18);
    speck(g, W, H * 0.78, r, 500, ['#ecce82', '#fff1c0'], 0.8, 2.4, 0.25, 0.55);
    g.fillStyle = '#8b5a2c'; g.fillRect(0, H * 0.78, W, H * 0.22); // クラスト
    speck(g, W, H, r, 1400, ['#a7743c', '#6b4220', '#c19058'], 0.8, 2.6, 0.4, 0.85);
    g.fillRect(0, H * 0.78 - 1, W, 0); g.globalAlpha = 1;
    return tex(c);
  }
  // チーズケーキの上面: 焼き色の縁 + ブルーベリーソースの渦
  function cheeseTop() {
    const c = canvas(512, 512), g = c.getContext('2d'), r = rnd(33);
    g.fillStyle = '#f5e3a2'; g.fillRect(0, 0, 512, 512);
    const rg = g.createRadialGradient(256, 256, 170, 256, 256, 256); rg.addColorStop(0, 'rgba(230,184,98,0)'); rg.addColorStop(1, 'rgba(214,160,76,0.9)');
    g.fillStyle = rg; g.fillRect(0, 0, 512, 512);
    speck(g, 512, 512, r, 250, ['#e8cc84', '#fff3c4'], 2, 7, 0.1, 0.3);
    g.lineCap = 'round';
    for (let pass = 0; pass < 2; pass++) { // ソースの渦
      g.strokeStyle = pass === 0 ? '#2e2468' : '#5b4aa8'; g.lineWidth = pass === 0 ? 14 : 5; g.globalAlpha = pass === 0 ? 0.95 : 0.7;
      g.beginPath();
      for (let a = 0; a < Math.PI * 2 * 3.1; a += 0.05) {
        const rad = 14 + a * 11.5, x = 256 + Math.cos(a) * rad, y = 256 + Math.sin(a) * rad;
        if (a === 0) g.moveTo(x, y); else g.lineTo(x, y);
      }
      g.stroke();
    }
    g.globalAlpha = 1;
    return tex(c);
  }
  // タルト台(生地)
  function pastryTex() {
    const c = canvas(256, 256), g = c.getContext('2d'), r = rnd(41);
    g.fillStyle = '#d9a650'; g.fillRect(0, 0, 256, 256);
    speck(g, 256, 256, r, 800, ['#b9812c', '#ecc277', '#a56f22'], 0.8, 3, 0.2, 0.6);
    for (let i = 0; i < 16; i++) { g.fillStyle = '#f2d391'; g.globalAlpha = 0.18; g.fillRect(0, r() * 256, 256, 3 + r() * 6); }
    g.globalAlpha = 1;
    return tex(c);
  }
  // カスタード上面
  function custardTex() {
    const c = canvas(256, 256), g = c.getContext('2d'), r = rnd(43);
    g.fillStyle = '#f7d66e'; g.fillRect(0, 0, 256, 256);
    speck(g, 256, 256, r, 200, ['#fbe69a', '#ebc45a'], 3, 14, 0.1, 0.25);
    return tex(c);
  }
  // ロールケーキの側面(焼き色のきつね色 + 粉糖)
  function rollSide() {
    const W = 512, H = 256, c = canvas(W, H), g = c.getContext('2d'), r = rnd(51);
    g.fillStyle = '#d9a24a'; g.fillRect(0, 0, W, H);
    speck(g, W, H, r, 1800, ['#c18a32', '#e8bb70', '#a8721e'], 0.8, 3, 0.25, 0.65);
    for (let i = 0; i < 24; i++) { g.fillStyle = '#b57c2a'; g.globalAlpha = 0.18; g.fillRect(r() * W, 0, 2 + r() * 8, H); }
    g.globalAlpha = 1;
    speck(g, W, H, r, 700, ['#fffdf5'], 1, 4, 0.3, 0.85); // 粉糖
    return tex(c);
  }
  // ロールケーキの断面(渦巻)
  function spiralTex() {
    const c = canvas(256, 256), g = c.getContext('2d'), r = rnd(53);
    g.fillStyle = '#f2d589'; g.fillRect(0, 0, 256, 256); // スポンジ
    g.strokeStyle = '#fffaf0'; g.lineCap = 'round'; g.lineWidth = 8;
    g.beginPath();
    for (let a = 0.6; a < Math.PI * 2 * 4.4; a += 0.03) {
      const rad = a * 4.6 + 2, x = 128 + Math.cos(a) * rad, y = 128 + Math.sin(a) * rad;
      if (a === 0.6) g.moveTo(x, y); else g.lineTo(x, y);
    }
    g.stroke();
    speck(g, 256, 256, r, 900, ['#dfb866', '#f8e4a8'], 0.6, 1.8, 0.3, 0.6);
    g.strokeStyle = '#c9902f'; g.lineWidth = 7; g.globalAlpha = 0.95; // 外側の焼き皮
    g.beginPath(); g.arc(128, 128, 124, 0, Math.PI * 2); g.stroke();
    g.globalAlpha = 1;
    return tex(c);
  }
  function strawberryTex() {
    const c = canvas(256, 256), g = c.getContext('2d'), r = rnd(61);
    const lg = g.createLinearGradient(0, 256, 0, 0); // v=0(下)が canvas の下
    lg.addColorStop(0, '#a60f1c'); lg.addColorStop(0.5, '#d41f2c'); lg.addColorStop(1, '#e8453f');
    g.fillStyle = lg; g.fillRect(0, 0, 256, 256);
    for (let i = 0; i < 150; i++) {
      const x = r() * 256, y = 14 + r() * 226;
      g.fillStyle = '#7a0a14'; g.globalAlpha = 0.5; g.beginPath(); g.ellipse(x + 0.8, y + 1.2, 2.2, 3.4, 0, 0, 6.3); g.fill();
      g.fillStyle = '#f6d878'; g.globalAlpha = 0.9; g.beginPath(); g.ellipse(x, y, 1.5, 2.6, 0, 0, 6.3); g.fill();
    }
    g.globalAlpha = 1;
    return tex(c);
  }
  function blueberryTex() {
    const c = canvas(128, 128), g = c.getContext('2d'), r = rnd(63);
    g.fillStyle = '#2c3678'; g.fillRect(0, 0, 128, 128);
    speck(g, 128, 128, r, 160, ['#8e9cc8', '#c6cde6'], 1, 4, 0.12, 0.35); // ブルームの粉
    g.fillStyle = '#161b4a'; g.fillRect(0, 0, 128, 12); // 頭の窪み
    return tex(c);
  }
  function raspberryTex() {
    const c = canvas(128, 128), g = c.getContext('2d');
    g.fillStyle = '#7a0c28'; g.fillRect(0, 0, 128, 128);
    for (let row = 0; row < 12; row++) for (let col = 0; col < 10; col++) {
      const x = col * 12.8 + (row % 2) * 6.4, y = row * 10.7 + 5;
      g.fillStyle = (row + col) % 3 === 0 ? '#e64566' : '#cf2149';
      g.beginPath(); g.arc(x, y, 5.6, 0, Math.PI * 2); g.fill();
      g.fillStyle = 'rgba(255,200,210,0.5)'; g.beginPath(); g.arc(x - 1.5, y - 1.8, 1.6, 0, Math.PI * 2); g.fill();
    }
    return tex(c);
  }
  function kiwiTex() {
    const c = canvas(128, 128), g = c.getContext('2d'), r = rnd(65);
    g.fillStyle = '#8a6a3a'; g.fillRect(0, 0, 128, 128);
    g.fillStyle = '#7fb93f'; g.beginPath(); g.arc(64, 64, 58, 0, Math.PI * 2); g.fill();
    const rg = g.createRadialGradient(64, 64, 8, 64, 64, 56); rg.addColorStop(0, '#e6efb8'); rg.addColorStop(0.35, '#b6d870'); rg.addColorStop(1, '#78b238');
    g.fillStyle = rg; g.beginPath(); g.arc(64, 64, 55, 0, Math.PI * 2); g.fill();
    g.strokeStyle = '#eef3cc'; g.globalAlpha = 0.55; g.lineWidth = 1.4; // 放射状の筋
    for (let a = 0; a < 36; a++) { const t = a / 36 * Math.PI * 2; g.beginPath(); g.moveTo(64 + Math.cos(t) * 10, 64 + Math.sin(t) * 10); g.lineTo(64 + Math.cos(t) * 50, 64 + Math.sin(t) * 50); g.stroke(); }
    g.globalAlpha = 1;
    for (let a = 0; a < 30; a++) { const t = a / 30 * Math.PI * 2 + r() * 0.1, rr = 22 + r() * 5; g.fillStyle = '#1c1c14'; g.beginPath(); g.ellipse(64 + Math.cos(t) * rr, 64 + Math.sin(t) * rr, 1.6, 2.6, t, 0, Math.PI * 2); g.fill(); }
    return tex(c);
  }
  function creamStripeTex() {
    const c = canvas(64, 128), g = c.getContext('2d');
    g.fillStyle = '#fffaf0'; g.fillRect(0, 0, 64, 128);
    for (let i = 0; i < 9; i++) { g.fillStyle = i % 2 ? '#f1e6cd' : '#ffffff'; g.globalAlpha = 0.6; g.fillRect(0, 128 - i * 14 - 12, 64, 7); }
    g.globalAlpha = 1;
    return tex(c);
  }

  // ---------- 材質 ----------
  const woodDark = new THREE.MeshStandardMaterial({ map: woodTex('#4a2f1c', '#1d0f06', 7, 512, 128), roughness: 0.6, metalness: 0 });
  const woodMain = new THREE.MeshStandardMaterial({ map: woodTex('#6b4429', '#2a160a', 8, 512, 256), roughness: 0.5, metalness: 0 });
  const woodCap = new THREE.MeshStandardMaterial({ map: woodTex('#7e5333', '#35200f', 9, 512, 256), roughness: 0.42, metalness: 0 });
  const brass = new THREE.MeshStandardMaterial({ color: 0xe6cf98, roughness: 0.35, metalness: 0.6 });
  const steel = new THREE.MeshStandardMaterial({ color: 0xe4e7ea, roughness: 0.32, metalness: 0.6 });
  const nameplate = new THREE.MeshStandardMaterial({ map: plateTex(), roughness: 0.4, metalness: 0.5, color: 0xffffff });
  const marble = new THREE.MeshStandardMaterial({ map: marbleTex(), roughness: 0.22, metalness: 0 });
  const linen = new THREE.MeshStandardMaterial({ map: linenTex(), roughness: 0.9, metalness: 0 });
  const lightMat = new THREE.MeshStandardMaterial({ color: 0xfffbe8, emissive: 0xfff0c0, emissiveIntensity: 1.1, roughness: 0.5 });
  function glassMat(seed) {
    return new THREE.MeshPhysicalMaterial({ color: 0xe8f6f4, roughness: 0.04, metalness: 0, transparent: true, opacity: 0.25, alphaMap: glassAlpha(seed), depthWrite: false });
  }
  const porcelain = new THREE.MeshPhysicalMaterial({ color: 0xf9f7f1, roughness: 0.2, metalness: 0, emissive: 0x22211e, clearcoat: 1, clearcoatRoughness: 0.08 });

  // ---------- 寸法 ----------
  const FLOOR = 6.5;   // 下段の上面
  const SHELF = 31.0;  // 上段の上面
  const PX = 37.4, PZ = 19.9; // 柱の中心

  // ---------- 台座(くるみ材) ----------
  box(group, 76.4, 2, 41.4, woodDark, 0, 1, 0);          // 沓摺り
  box(group, 79.2, 2.8, 44.2, woodMain, 0, 3.4, 0);      // 胴
  box(group, 80, 1.2, 45, woodCap, 0, 5.4, 0);           // 天板の縁
  box(group, 20, 2.2, 0.3, nameplate, 0, 3.4, 22.25);    // 真鍮の銘板

  // ---------- 金色の細いフレーム ----------
  [[-1, -1], [1, -1], [-1, 1], [1, 1]].forEach(function (s) { box(group, 1.2, 49, 1.2, brass, s[0] * PX, 30.5, s[1] * PZ); }); // 柱 y 6..55
  [-1, 1].forEach(function (s) {
    box(group, 73.6, 1.2, 1.2, brass, 0, 54.4, s * PZ); // 上の梁 前後
    box(group, 73.6, 1.2, 1.2, brass, 0, 6.6, s * PZ);  // 下の枠 前後
    box(group, 1.2, 1.2, 38.6, brass, s * PX, 54.4, 0); // 上 左右
    box(group, 1.2, 1.2, 38.6, brass, s * PX, 6.6, 0);  // 下 左右
  });

  // ---------- 棚 ----------
  box(group, 73.6, 0.4, 38.6, linen, 0, FLOOR - 0.2, 0);          // 下段: 麻のクロス
  box(group, 73.6, 1.0, 38.6, marble, 0, SHELF - 0.5, 0);         // 上段: 大理石
  box(group, 73.6, 1.0, 1.2, steel, 0, SHELF - 0.5, PZ);          // 棚の縁(前)
  box(group, 73.6, 1.0, 1.2, steel, 0, SHELF - 0.5, -PZ);
  box(group, 1.2, 1.0, 38.6, steel, PX, SHELF - 0.5, 0);
  box(group, 1.2, 1.0, 38.6, steel, -PX, SHELF - 0.5, 0);

  // ---------- 内部の照明(emissive の細い帯) ----------
  // 光源そのものなので影は落とさない(落とすとケーキに大きな影ができる)
  [-15, 15].forEach(function (z) {
    box(group, 66, 0.3, 1.6, lightMat, 0, 53.2, z).castShadow = false; // 天井裏
    box(group, 66, 0.3, 1.6, lightMat, 0, SHELF - 1.15, z).castShadow = false; // 上段の裏
  });

  // ---------- ガラス ----------
  const gf = glassMat(1), gb1 = glassMat(2), gb2 = glassMat(3), gl = glassMat(4), gr = glassMat(5), gt = glassMat(6);
  function glass(w, h, d, m, x, y, z) { const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), m); mesh.receiveShadow = true; mesh.castShadow = false; mesh.position.set(x, y, z); mesh.renderOrder = 10; group.add(mesh); return mesh; }
  glass(73.6, 46.6, 0.4, gf, 0, 30.5, PZ);          // 前
  glass(37.2, 46.6, 0.4, gb1, -18.2, 30.5, -PZ + 0.25); // 背: 引き違い戸 2 枚
  glass(37.2, 46.6, 0.4, gb2, 18.2, 30.5, -PZ - 0.25);
  glass(0.4, 46.6, 38.6, gl, -PX, 30.5, 0);         // 左
  glass(0.4, 46.6, 38.6, gr, PX, 30.5, 0);          // 右
  glass(73.6, 0.4, 38.6, gt, 0, 53.6, 0);           // 天
  box(group, 0.7, 14, 0.7, steel, -1.2, 30.5, -PZ + 0.8); // 戸の取っ手
  box(group, 0.7, 14, 0.7, steel, 1.2, 30.5, -PZ - 0.8);

  // ---------- 皿(白磁)。R=皿の半径、stand=ケーキスタンド(脚付き) ----------
  function plateMesh(R, stand) {
    let pts;
    if (stand) {
      pts = [[0, 0], [5, 0], [5.1, 0.3], [1.3, 0.8], [0.9, 2.7], [2.6, 3.1], [R - 1, 3.8], [R, 4.4], [R + 0.1, 4.55], [R - 0.4, 4.57], [R - 1.2, 4.1], [R * 0.45, 3.85], [0, 3.85]];
    } else {
      pts = [[0, 0], [5.5, 0], [5.7, 0.35], [R - 1, 0.95], [R, 1.5], [R + 0.1, 1.62], [R - 0.4, 1.64], [R - 1.2, 1.2], [R * 0.45, 0.95], [0, 0.95]];
    }
    return { mesh: new THREE.Mesh(lathe(pts, 64), porcelain), top: stand ? 3.85 : 0.95 };
  }
  // 値札(皿の手前に斜めに立てる)
  function tag(par, z, l1, l2, x) {
    const m = put(par, new THREE.Mesh(new THREE.BoxGeometry(5.2, 2.7, 0.15), new THREE.MeshStandardMaterial({ map: tagTex(l1, l2), roughness: 0.7 })), x || 0, 1.3, z);
    m.rotation.x = -0.32; return m;
  }

  // ---------- 共通のジオメトリ(インスタンス用) ----------
  const strawGeo = lathe([[0, 0], [0.35, 0.05], [0.7, 0.25], [0.9, 0.55], [1.0, 0.95], [0.95, 1.3], [0.75, 1.65], [0.5, 1.95], [0.25, 2.2], [0, 2.35]], 18);
  const strawMat = food(strawberryTex(), { rough: 0.35, coat: 0.6 });
  const dollopGeo = lathe([[0, 0], [1.0, 0], [1.05, 0.2], [0.9, 0.45], [0.85, 0.55], [0.7, 0.75], [0.6, 0.95], [0.4, 1.2], [0.2, 1.45], [0, 1.7]], 20);
  const dollopMat = food(creamStripeTex(), { rough: 0.45 });
  const leafGeo = new THREE.SphereGeometry(1, 10, 6);
  const leafMat = food(null, { color: 0x3f9448, rough: 0.55, coat: 0.3 });
  const blueGeo = new THREE.SphereGeometry(0.95, 14, 10);
  const blueMat = food(blueberryTex(), { rough: 0.5 });

  // ======== 上段・左: いちごのショートケーキ(スタンド) ========
  (function () {
    const g = new THREE.Group(); g.position.set(-19, SHELF, 1); group.add(g);
    const pl = plateMesh(11, true); put(g, pl.mesh, 0, 0, 0);
    const H = 8.5, R = 8.5, y0 = pl.top;
    const sideM = food(shortcakeSide(), { rough: 0.75 }), topM = food(creamTop(22), { rough: 0.5 });
    put(g, new THREE.Mesh(new THREE.CylinderGeometry(R, R, H, 64), [sideM, topM, topM]), 0, y0 + H / 2, 0);
    const top = y0 + H, list = [], dl = [], ll = [];
    for (let i = 0; i < 5; i++) { const a = i / 5 * Math.PI * 2 + 0.3; list.push({ p: [Math.cos(a) * 4.7, top - 0.05, Math.sin(a) * 4.7], r: [Math.sin(a) * 0.18, a * 3, -Math.cos(a) * 0.18], s: 1.15 }); }
    list.push({ p: [0, top - 0.05, 0], r: [0.1, 1, 0], s: 1.3 });
    for (let i = 0; i < 10; i++) { const a = i / 10 * Math.PI * 2; dl.push({ p: [Math.cos(a) * 7.1, top - 0.05, Math.sin(a) * 7.1], r: [0, a, 0], s: 0.95 }); }
    ll.push({ p: [1.6, top + 0.15, 1.3], r: [0, 0.6, 0.35], s: [1.5, 0.12, 0.85] }, { p: [-1.2, top + 0.15, 1.9], r: [0, -0.6, -0.35], s: [1.5, 0.12, 0.85] });
    g.add(inst(strawGeo, strawMat, list)); g.add(inst(dollopGeo, dollopMat, dl)); g.add(inst(leafGeo, leafMat, ll));
    tag(g, 15.5, '苺ショート', '¥520');
  })();

  // ======== 上段・右: チーズケーキ(スタンド) ========
  (function () {
    const g = new THREE.Group(); g.position.set(19, SHELF, 1); group.add(g);
    const pl = plateMesh(12, true); put(g, pl.mesh, 0, 0, 0);
    const H = 6.5, R = 9.2, y0 = pl.top;
    put(g, new THREE.Mesh(new THREE.CylinderGeometry(R, R, H, 64), [food(cheeseSide(), { rough: 0.7 }), food(cheeseTop(), { rough: 0.3, coat: 0.5 }), food(null, { color: 0x8b5a2c })]), 0, y0 + H / 2, 0);
    const top = y0 + H, bl = [], ll = [];
    for (let i = 0; i < 6; i++) { const a = i / 6 * Math.PI * 2 + 0.2; bl.push({ p: [Math.cos(a) * 5.6, top + 0.7, Math.sin(a) * 5.6], r: [0, a, 0], s: [1, 0.9, 1] }); }
    bl.push({ p: [0.4, top + 0.7, -0.3], s: [1.05, 0.95, 1.05] });
    ll.push({ p: [2.2, top + 0.15, 1.4], r: [0, 0.5, 0.3], s: [1.4, 0.12, 0.8] }, { p: [3.3, top + 0.2, 0.3], r: [0, -0.4, -0.3], s: [1.4, 0.12, 0.8] });
    g.add(inst(blueGeo, blueMat, bl)); g.add(inst(leafGeo, leafMat, ll));
    tag(g, 16, 'チーズ', '¥480');
  })();

  // ======== 下段・左: フルーツタルト ========
  (function () {
    const g = new THREE.Group(); g.position.set(-20, FLOOR, 0); group.add(g);
    const pl = plateMesh(12.5, false); put(g, pl.mesh, 0, 0, 0);
    const y0 = pl.top;
    // タルト台: 縁をフルート状に波打たせた回転体(外壁・縁・内壁・底)
    const geo = lathe([[0, 0], [9.6, 0], [10.4, 0.25], [10.9, 3.4], [10.7, 3.65], [10.2, 3.6], [9.95, 3.1], [9.75, 1.0], [0, 1.0]], 96);
    const p = geo.attributes.position;
    for (let i = 0; i < p.count; i++) {
      const x = p.getX(i), z = p.getZ(i), th = Math.atan2(x, z), k = 1 + 0.02 * Math.sin(th * 30);
      p.setX(i, x * k); p.setZ(i, z * k);
    }
    geo.computeVertexNormals();
    put(g, new THREE.Mesh(geo, food(pastryTex(), { rough: 0.65 })), 0, y0, 0);
    const ctop = y0 + 3.05; // カスタードの上面
    put(g, new THREE.Mesh(new THREE.CylinderGeometry(9.8, 9.8, 2.1, 56), [food(null, { color: 0xf3d070 }), food(custardTex(), { rough: 0.25, coat: 0.8 }), food(null, { color: 0xf3d070 })]), 0, ctop - 1.05, 0);
    const kiwi = [], straw = [], rasp = [], mand = [], blue = [];
    for (let i = 0; i < 8; i++) {
      const a = i / 8 * Math.PI * 2, x = Math.sin(a) * 7.5, z = Math.cos(a) * 7.5;
      if (i % 2 === 0) kiwi.push({ p: [x, ctop + 0.28, z], r: [0, a, 0] });
      else straw.push({ p: [x, ctop - 0.1, z], r: [Math.sin(a) * 0.35, a, -Math.cos(a) * 0.35], s: 1.05 });
    }
    for (let i = 0; i < 8; i++) {
      const a = (i + 0.5) / 8 * Math.PI * 2, x = Math.sin(a) * 4.3, z = Math.cos(a) * 4.3;
      if (i % 2 === 0) rasp.push({ p: [x, ctop + 1.0, z], r: [0, a, 0], s: [1.05, 1.15, 1.05] });
      else mand.push({ p: [x, ctop + 0.55, z], r: [0, a + 1.57, 0], s: [1.6, 0.75, 0.9] });
    }
    rasp.push({ p: [0, ctop + 1.15, 0], r: [0, 1, 0], s: [1.1, 1.2, 1.1] });
    [[1.5, 0.8], [-1.4, 1.2], [0.2, -1.8], [-1.8, -1.0]].forEach(function (q) { blue.push({ p: [q[0], ctop + 0.8, q[1]], s: [1, 0.9, 1] }); });
    g.add(inst(new THREE.CylinderGeometry(2.1, 2.1, 0.5, 28), food(kiwiTex(), { rough: 0.3, coat: 0.7 }), kiwi));
    g.add(inst(strawGeo, strawMat, straw));
    const rb = raspberryTex();
    g.add(inst(new THREE.SphereGeometry(1, 16, 12), food(rb, { rough: 0.45, bump: rb, bumpScale: 1.5 }), rasp));
    g.add(inst(new THREE.SphereGeometry(1, 14, 8), food(null, { color: 0xf08a1c, rough: 0.3, coat: 0.7 }), mand));
    g.add(inst(blueGeo, blueMat, blue));
    tag(g, 15.5, 'フルーツ', '¥580');
  })();

  // ======== 下段・右: ロールケーキ(丸太 + 切り分け2つ) ========
  (function () {
    const g = new THREE.Group(); g.position.set(15.5, FLOOR, 0); group.add(g);
    const pl = plateMesh(12.5, false); pl.mesh.scale.set(1.6, 1, 1); put(g, pl.mesh, 0, 0, 0); // 楕円の皿
    const y0 = pl.top, RR = 4.8, sp = food(spiralTex(), { rough: 0.7 }), sd = food(rollSide(), { rough: 0.8 });
    const log = put(g, new THREE.Mesh(new THREE.CylinderGeometry(RR, RR, 15, 48), [sd, sp, sp]), -6.5, y0 + RR, 0);
    log.rotation.z = Math.PI / 2;
    [[8.2, -2.6, 0.12], [13.2, 2.6, -0.1]].forEach(function (s) { // 切り分け(断面を正面に)
      const m = put(g, new THREE.Mesh(new THREE.CylinderGeometry(RR, RR, 2.6, 40), [sd, sp, sp]), s[0], y0 + RR, s[1]);
      m.rotation.x = Math.PI / 2; m.rotation.z = s[2];
    });
    // 丸太の上: クリームの絞りといちご
    const top = y0 + RR * 2, dl = [], sl = [];
    [-12, -6.5, -1].forEach(function (x) { dl.push({ p: [x, top - 0.2, 0], s: 0.9 }); sl.push({ p: [x, top + 1.1, 0], r: [0, x, 0.1], s: 0.7 }); });
    g.add(inst(dollopGeo, dollopMat, dl)); g.add(inst(strawGeo, strawMat, sl));
    tag(g, 15.5, 'ロール', '¥450', -1);
  })();

  return group;
};
