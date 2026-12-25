// 本のぎっしり入った木の本棚(カフェ・書斎の家具シリーズ)
// 寸法: 幅90 x 高さ180 x 奥行30 cm、棚5段。原点=足元中心、底面 y=0、正面 +Z(背表紙が +Z を向く)。
// 本は全部を1つの BufferGeometry に結合し、背表紙アトラス(1024px CanvasTexture)を UV で割り当てる。
window.MODELS = window.MODELS || {};
window.MODELS.bookshelf = function () {
  const g = new THREE.Group();

  // ---- 乱数(毎回同じ形になるよう固定シード) ----
  let seed = 20261204;
  const rnd = () => {
    seed = (seed + 0x6D2B79F5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
  const R = (a, b) => a + (b - a) * rnd();
  const pick = (arr) => arr[Math.floor(rnd() * arr.length)];
  const add = (o, parent) => {
    o.traverse((m) => { if (m.isMesh) { m.castShadow = true; m.receiveShadow = true; } });
    (parent || g).add(o);
    return o;
  };

  // ================= 木目テクスチャ(木目は u 方向に流れる) =================
  function makeWood() {
    const W = 1024, H = 256; // u=120cm, v=30cm を表す
    const cv = document.createElement('canvas'); cv.width = W; cv.height = H;
    const ctx = cv.getContext('2d');
    const img = ctx.createImageData(W, H), px = img.data;
    const knots = [];
    for (let i = 0; i < 5; i++) { const ry = R(5, 10); knots.push({ x: R(0, W), y: R(0, H), ry, rx: ry * R(2.2, 3.2) }); }
    const ringVar = []; for (let i = 0; i < 400; i++) ringVar.push(0.45 + 0.55 * rnd());
    const rowShift = []; for (let y = 0; y < H; y++) rowShift.push(rnd() * 200);
    const hash = (n) => { const s = Math.sin(n * 127.1) * 43758.5453; return s - Math.floor(s); };
    const TAU = Math.PI * 2, N = 34;
    const L = [164, 108, 64], D = [74, 42, 22];
    for (let y = 0; y < H; y++) {
      for (let x = 0; x < W; x++) {
        const X = x / W, Y = y / H;
        let warp = 0.035 * Math.sin(TAU * (2 * X + 0.13)) + 0.02 * Math.sin(TAU * (5 * X + 3 * Y) + 1.3)
          + 0.012 * Math.sin(TAU * (11 * X - 2 * Y) + 0.5);
        let knotDark = 0;
        for (const k of knots) {
          let dx = x - k.x, dy = y - k.y;
          if (dx > W / 2) dx -= W; if (dx < -W / 2) dx += W;
          if (dy > H / 2) dy -= H; if (dy < -H / 2) dy += H;
          const e = (dx / (k.rx * 3)) ** 2 + (dy / (k.ry * 3)) ** 2;
          warp -= (k.ry * 2.0 / H) * (dy / (Math.abs(dy) + k.ry)) * Math.exp(-e);
          const e0 = (dx / k.rx) ** 2 + (dy / k.ry) ** 2;
          if (e0 < 1) knotDark = Math.max(knotDark, 0.55 + 0.25 * Math.sin(Math.sqrt(e0) * 14));
          else if (e0 < 1.8) knotDark = Math.max(knotDark, 0.3 * (1.8 - e0) / 0.8);
        }
        const rc = (Y + warp) * N + 0.6 * Math.sin(TAU * (3 * Y + X));
        const f = rc - Math.floor(rc);
        const band = f < 0.28 ? Math.pow(1 - f / 0.28, 1.6) * ringVar[((Math.floor(rc) % 400) + 400) % 400] : 0;
        const pore = hash(y * 131 + Math.floor((x + rowShift[y]) / 23)) > 0.82 ? 0.1 : 0;
        let dark = 0.1 + band * 0.62 + pore;
        dark = Math.max(dark, knotDark);
        // 使い込んだ色ムラ(低周波)と板ごとの色の違い
        const blot = 0.5 * Math.sin(TAU * (X + 2 * Y) + 0.7) + 0.3 * Math.sin(TAU * (3 * X - Y) + 2.1) + 0.2 * Math.sin(TAU * (7 * X + 4 * Y));
        let tone = 1 + 0.07 * blot + (Y < 0.5 ? 0.03 : -0.04);
        // 継ぎ目(板の接ぎ合わせ)
        const sd = Math.min(Math.abs(y - 0), Math.abs(y - H / 2), Math.abs(y - H));
        if (sd < 1) tone *= 0.62; else if (sd < 2) tone *= 0.88;
        dark = Math.min(1, dark);
        const i = (y * W + x) * 4;
        for (let c = 0; c < 3; c++) px[i + c] = Math.min(255, (L[c] + (D[c] - L[c]) * dark) * tone);
        px[i + 3] = 255;
      }
    }
    ctx.putImageData(img, 0, 0);
    const tex = new THREE.CanvasTexture(cv);
    tex.wrapS = tex.wrapT = THREE.RepeatWrapping; tex.anisotropy = 8;
    return tex;
  }
  const woodTex = makeWood();
  const woodMat = new THREE.MeshStandardMaterial({ map: woodTex, bumpMap: woodTex, bumpScale: 0.025, roughness: 0.68 });
  const backMat = new THREE.MeshStandardMaterial({ map: woodTex, bumpMap: woodTex, bumpScale: 0.02, roughness: 0.75, color: 0xb09c88 });

  // 世界座標ベースの UV を持つ箱。grain = 木目の向きの軸(0=x,1=y,2=z)
  function woodBox(w, h, d, cx, cy, cz, grain, mat, su, sv) {
    su = su || 120; sv = sv || 30;
    const geo = new THREE.BoxGeometry(w, h, d);
    const p = geo.attributes.position, n = geo.attributes.normal, uv = geo.attributes.uv;
    const ou = rnd() * 5, ov = rnd() * 5;
    for (let i = 0; i < p.count; i++) {
      const P = [p.getX(i) + cx, p.getY(i) + cy, p.getZ(i) + cz];
      const A = [Math.abs(n.getX(i)), Math.abs(n.getY(i)), Math.abs(n.getZ(i))];
      const a = A[0] > A[1] ? (A[0] > A[2] ? 0 : 2) : (A[1] > A[2] ? 1 : 2);
      const plane = [0, 1, 2].filter((k) => k !== a);
      let ua, va;
      if (plane.includes(grain)) { ua = grain; va = plane.find((k) => k !== grain); } else { ua = plane[0]; va = plane[1]; }
      uv.setXY(i, P[ua] / su + ou, P[va] / sv + ov);
    }
    const m = new THREE.Mesh(geo, mat);
    m.position.set(cx, cy, cz);
    return add(m);
  }

  // ================= 本体 =================
  const W = 90, H = 180, T = 2;          // 外寸・板厚
  const PLINTH = 9, TOP_T = 2.5;
  const innerL = -W / 2 + T, innerR = W / 2 - T; // -43..43
  const zBack = -15, zFront = 14.5;
  woodBox(T, H - TOP_T, 29.5, -W / 2 + T / 2, (H - TOP_T) / 2, (zBack + zFront) / 2, 1, woodMat);
  woodBox(T, H - TOP_T, 29.5, W / 2 - T / 2, (H - TOP_T) / 2, (zBack + zFront) / 2, 1, woodMat);
  woodBox(W, TOP_T, 30, 0, H - TOP_T / 2, 0, 0, woodMat); // 天板(前に0.5cm出す)
  woodBox(innerR - innerL, H - TOP_T - PLINTH, 0.6, 0, PLINTH + (H - TOP_T - PLINTH) / 2, zBack + 0.3, 1, backMat, 120, 24); // 背板
  woodBox(innerR - innerL, PLINTH, 1.5, 0, PLINTH / 2, 13.0, 0, woodMat); // 幅木(少し奥へ引っ込める)
  woodBox(innerR - innerL, T, 28.4, 0, PLINTH + T / 2, -0.2, 0, woodMat); // 地板
  const gap = (H - TOP_T - (PLINTH + T) - 4 * T) / 5; // 1段の内法 ≒ 31.7
  const bases = [];
  for (let i = 0; i < 5; i++) bases.push(PLINTH + T + i * (gap + T));
  for (let i = 0; i < 4; i++) woodBox(innerR - innerL, T, 28.4, 0, bases[i] + gap + T / 2, -0.2, 0, woodMat);

  // ================= 本 =================
  const PALETTE = ['#7a2a2a', '#1f3a5f', '#2f4f3a', '#b5892f', '#d9cfb8', '#232428', '#5a3b2a', '#6b2140',
    '#2c5d63', '#6d6f72', '#b0552c', '#8fa9c0', '#3d2f5b', '#a33b2f', '#e8e2d0', '#4f6b3a', '#c9b27c', '#304a7a', '#8a6a4a'];
  const BUNKO = [
    { base: '#efe7d6', band: '#1d4f91' }, { base: '#f3efe4', band: '#b72b2b' }, { base: '#e6d8b8', band: '#2f6b3a' },
    { base: '#2a3d66', band: '#d9c27a' }, { base: '#f0eee8', band: '#e08a1e' }, { base: '#7b2730', band: '#e9dcc0' },
  ];
  const KANJI = '星夜海風森花月光時計猫旅記録詩集物語図鑑入門概論数学幾何代数歴史哲学東京京都山川雪雨春秋冬夏灯台迷宮庭園航海手紙日記研究序説原論料理珈琲音楽美術建築小説全集白鯨銀河鉄道砂丘夜明影魚';
  const LATIN = ['ATLAS', 'BOTANICA', 'ARCHITECTURE', 'COSMOS', 'DESIGN', 'MAPS', 'BIRDS', 'OCEAN', 'TYPE', 'PHOTO', 'GEOMETRY', 'GARDENS'];
  const title = (a, b) => { let s = ''; const n = Math.floor(R(a, b + 1)); for (let i = 0; i < n; i++) s += pick(KANJI); return s; };

  const books = [];
  function mkBook(kind) {
    const b = { kind };
    if (kind === 'bunko') { b.h = R(14.8, 15.3); b.d = 10.5; b.t = R(0.9, 2.2); }
    else if (kind === 'shinsho') { b.h = 17.3; b.d = 10.6; b.t = R(0.8, 1.6); }
    else if (kind === 'big') { b.h = R(25, 30.2); b.d = R(20, 24); b.t = R(2.5, 5); }
    else { b.h = R(19, 26); b.d = R(14, 20); b.t = R(1.8, 4.5); }
    if (kind === 'bunko' || kind === 'shinsho') { b.series = pick(BUNKO); b.color = b.series.base; b.design = 'bunko'; }
    else { b.color = pick(PALETTE); b.design = kind === 'big' && rnd() < 0.6 ? 'latin' : pick(['gold', 'gold', 'obi', 'label', 'plain']); }
    return b;
  }
  const mixed = () => mkBook(rnd() < 0.6 ? 'hard' : (rnd() < 0.5 ? 'bunko' : 'shinsho'));
  const Mt = (x, y, z) => new THREE.Matrix4().makeTranslation(x, y, z);
  const Mz = (a) => new THREE.Matrix4().makeRotationZ(a);
  const My = (a) => new THREE.Matrix4().makeRotationY(a);
  const place = (b, M) => { b.M = M; books.push(b); return b; };
  const zf = (b) => (b.d < 12 ? 13.0 : 13.6) + R(-0.35, 0.35);

  // 立てて詰める。戻り値 = {x: 右端, last: 最後の本}
  function packRow(xa, xb, yb, gen, maxH) {
    let x = xa, last = null;
    for (let guard = 0; guard < 80; guard++) {
      const b = gen();
      if (maxH && b.h > maxH) b.h = maxH - R(0, 2);
      if (x + b.t > xb) {
        const rest = xb - x - 0.05;
        if (rest > 0.8) { b.t = rest; } else break;
      }
      place(b, Mt(x + b.t / 2, yb, zf(b)));
      x += b.t + R(0.02, 0.15); last = b;
      if (x >= xb - 0.8) break;
    }
    return { x, last };
  }
  // 左の本に寄りかかる本
  function lean(xn, hn, yb, b, th) {
    const xl = b.h * Math.cos(th) < hn ? xn + b.h * Math.sin(th) : xn + hn * Math.tan(th);
    place(b, Mt(xl, yb, zf(b)).multiply(Mz(th)).multiply(Mt(b.t / 2, 0, 0)));
    return xl + b.t * Math.cos(th);
  }
  // 横に寝かせて積む(右端 xr にそろえる)。戻り値 = 積んだ上端の y
  function stack(xr, yb, list) {
    let y = yb;
    for (const b of list) {
      const xs = xr - b.h - R(0, 1.2);
      place(b, Mt(xs, y + b.t / 2, zf(b) - R(0, 0.6)).multiply(My(R(-0.04, 0.04))).multiply(Mz(-Math.PI / 2)));
      y += b.t;
    }
    return y;
  }
  const flatBook = (kind, hMax) => { const b = mkBook(kind); if (hMax) b.h = Math.min(b.h, hMax); b.t = Math.min(b.t, kind === 'big' ? 3.5 : 3); return b; };

  // 段0(最下段): 大判の本をぎっしり + 右に画集の横積み
  packRow(innerL, 11.5, bases[0], () => mkBook(rnd() < 0.7 ? 'big' : 'hard'), gap - 1);
  stack(innerR - 0.3, bases[0], [flatBook('big', 30), flatBook('big', 29), flatBook('big', 28)]);
  // 段1: ハードカバーを詰めて、1冊寄りかかり、右に観葉植物
  const r1 = packRow(innerL, 14, bases[1], () => mkBook(rnd() < 0.85 ? 'hard' : 'shinsho'), gap - 2);
  const b1 = mkBook('hard'); b1.h = 24; b1.t = 3;
  lean(r1.x, r1.last.h, bases[1], b1, 0.33);
  // 段2: 文庫の列(左)+ブックエンド、空き(置き時計)、右端にハードカバー数冊
  const BE = 0.18; // ブックエンドの底板の厚み
  let runSeries = pick(BUNKO), runLeft = 0;
  const bunkoGen = () => {
    if (runLeft <= 0) { runSeries = pick(BUNKO); runLeft = Math.floor(R(3, 9)); }
    runLeft--; const b = mkBook(rnd() < 0.85 ? 'bunko' : 'shinsho'); b.series = runSeries; b.color = runSeries.base; return b;
  };
  const r2 = packRow(innerL, -1.5, bases[2] + BE, bunkoGen);
  packRow(27, innerR, bases[2], () => mkBook('hard'), gap - 2);
  // 段3: 混在で詰め、寄りかかり、空き(額)、右に横積み+マグカップ
  const r3 = packRow(innerL, -9, bases[3], mixed, gap - 2);
  const b3 = mkBook('hard'); b3.h = 22; b3.t = 2.6;
  lean(r3.x, r3.last.h, bases[3], b3, 0.42);
  const stackTop3 = stack(innerR - 0.5, bases[3], [flatBook('hard', 22), flatBook('hard', 21), flatBook('hard', 20)]);
  // 段4(最上段): ぎっしり。中央の文庫の上に2冊寝かせる
  packRow(innerL, -12, bases[4], () => mkBook('hard'), gap - 2);
  const r4 = packRow(-12, 13, bases[4], bunkoGen);
  stack(r4.x - 0.5, bases[4] + 15.4, [flatBook('hard', 22), flatBook('hard', 20)]);
  packRow(r4.x + 0.1, innerR, bases[4], () => mkBook(rnd() < 0.5 ? 'hard' : 'big'), gap - 2);

  // ---- 背表紙アトラス ----
  const AT = 1024, CW = 32, CH = 198, COLS = 32, ROWS = 5, PAGE_Y = 992;
  const atlas = document.createElement('canvas'); atlas.width = atlas.height = AT;
  const ac = atlas.getContext('2d');
  ac.fillStyle = '#888'; ac.fillRect(0, 0, AT, AT);
  const lum = (hex) => { const v = parseInt(hex.slice(1), 16); return (0.3 * (v >> 16) + 0.59 * ((v >> 8) & 255) + 0.11 * (v & 255)) / 255; };
  const MINCHO = '"Hiragino Mincho ProN","Yu Mincho","Noto Serif CJK JP",serif';
  function vtext(str, cx, y0, y1, fs, color) {
    const n = str.length; if (!n || y1 <= y0) return;
    const step = Math.min(fs * 1.12, (y1 - y0) / n), f = Math.min(fs, step / 1.05);
    ac.fillStyle = color; ac.font = `bold ${f}px ${MINCHO}`; ac.textAlign = 'center'; ac.textBaseline = 'top';
    for (let i = 0; i < n; i++) ac.fillText(str[i], cx, y0 + i * step);
  }
  function drawSpine(b, x0, y0) {
    // 左2pxは表紙の色(表紙面の UV がここを指す)
    ac.setTransform(1, 0, 0, 1, 0, 0);
    ac.fillStyle = b.color; ac.fillRect(x0, y0, CW, CH);
    const w = b.t * 10, h = b.h * 10; // 単位 mm
    ac.setTransform((CW - 2) / w, 0, 0, CH / h, x0 + 2, y0);
    ac.save(); ac.beginPath(); ac.rect(0, 0, w, h); ac.clip();
    const light = lum(b.color) > 0.55;
    const ink = light ? '#2a2420' : '#f2ece0';
    const gold = '#d9b25c';
    const fs = Math.min(w * 0.58, 11);
    if (b.design === 'bunko') {
      const s = b.series;
      ac.fillStyle = s.band; ac.fillRect(0, 0, w, 20);
      ac.fillStyle = light ? '#fff' : '#222'; ac.fillRect(w * 0.3, 7, w * 0.4, 6);
      vtext(title(2, 6), w / 2, 26, h * 0.64, fs, lum(s.base) > 0.55 ? '#1e1a18' : '#f4eedd');
      vtext(title(2, 4), w / 2, h * 0.68, h - 20, fs * 0.6, lum(s.base) > 0.55 ? '#4a4440' : '#d8d0c0');
      ac.fillStyle = s.band; ac.beginPath(); ac.arc(w / 2, h - 10, Math.min(w * 0.3, 4), 0, Math.PI * 2); ac.fill();
    } else if (b.design === 'gold') {
      ac.fillStyle = gold;
      ac.fillRect(0, 10, w, 1.6); ac.fillRect(0, 14, w, 0.7); ac.fillRect(0, h - 11.6, w, 1.6); ac.fillRect(0, h - 15, w, 0.7);
      if (rnd() < 0.5) { ac.fillRect(0, h * 0.7, w, 1.2); }
      vtext(title(2, 6), w / 2, 24, h * 0.66, fs, gold);
      vtext(title(2, 3), w / 2, h * 0.73, h - 22, fs * 0.6, gold);
    } else if (b.design === 'obi') {
      const oc = pick(['#f1d34a', '#f4f1ea', '#d23a2f', '#1d1d1d', '#7fb7c9']);
      ac.fillStyle = oc; ac.fillRect(0, h * 0.72, w, h * 0.28);
      vtext(title(3, 6), w / 2, 14, h * 0.68, fs, ink);
      vtext(title(3, 5), w / 2, h * 0.75, h - 8, fs * 0.5, lum(oc) > 0.55 ? '#b0201a' : '#fff');
    } else if (b.design === 'label') {
      ac.fillStyle = '#efe6cf'; ac.fillRect(w * 0.12, h * 0.1, w * 0.76, h * 0.42);
      ac.strokeStyle = '#6a5a40'; ac.lineWidth = 0.5; ac.strokeRect(w * 0.16, h * 0.1 + 2, w * 0.68, h * 0.42 - 4);
      vtext(title(2, 5), w / 2, h * 0.1 + 5, h * 0.52 - 5, fs * 0.85, '#2a2420');
      ac.fillStyle = gold; ac.fillRect(0, h - 14, w, 1);
    } else if (b.design === 'latin') {
      ac.fillStyle = light ? '#3a3028' : gold;
      ac.fillRect(0, 8, w, 1); ac.fillRect(0, h - 9, w, 1);
      ac.save(); ac.translate(w / 2, 22); ac.rotate(Math.PI / 2);
      ac.font = `bold ${Math.min(w * 0.5, 16)}px Georgia,"Times New Roman",serif`; ac.textBaseline = 'middle'; ac.textAlign = 'left';
      ac.fillText(pick(LATIN), 0, 0, h * 0.62); ac.restore();
      ac.fillRect(w * 0.25, h - 30, w * 0.5, w * 0.5);
    } else { // plain
      vtext(title(2, 7), w / 2, 16, h * 0.7, fs, ink);
      ac.fillStyle = ink; ac.beginPath(); ac.arc(w / 2, h - 12, Math.min(w * 0.25, 3.5), 0, Math.PI * 2); ac.fill();
    }
    // 丸みの陰影と、上端のすれ
    const gr = ac.createLinearGradient(0, 0, w, 0);
    gr.addColorStop(0, 'rgba(0,0,0,0.32)'); gr.addColorStop(0.22, 'rgba(0,0,0,0)'); gr.addColorStop(0.5, 'rgba(255,255,255,0.07)');
    gr.addColorStop(0.78, 'rgba(0,0,0,0)'); gr.addColorStop(1, 'rgba(0,0,0,0.35)');
    ac.fillStyle = gr; ac.fillRect(0, 0, w, h);
    ac.fillStyle = 'rgba(255,255,255,0.08)'; ac.fillRect(0, 0, w, 2.5);
    ac.fillStyle = 'rgba(0,0,0,0.12)'; ac.fillRect(0, h - 2.5, w, 2.5);
    ac.restore();
    ac.setTransform(1, 0, 0, 1, 0, 0);
  }
  // 小口(ページの束)
  ac.fillStyle = '#e9dfc6'; ac.fillRect(0, PAGE_Y, AT, AT - PAGE_Y);
  for (let y = PAGE_Y; y < AT; y++) { ac.fillStyle = `rgba(120,100,70,${R(0.02, 0.14)})`; ac.fillRect(0, y, AT, 1); }
  ac.fillStyle = '#5c4636'; ac.fillRect(0, PAGE_Y, AT, 3); ac.fillRect(0, AT - 3, AT, 3);

  // ---- 結合ジオメトリ ----
  const pos = [], nor = [], uvs = [], idx = [];
  const V = (x, y, z) => new THREE.Vector3(x, y, z);
  books.forEach((b, i) => {
    const c = i % (COLS * ROWS), x0 = (c % COLS) * CW, y0 = Math.floor(c / COLS) * CH;
    if (i < COLS * ROWS) drawSpine(b, x0, y0);
    const t = b.t, h = b.h, d = b.d, M = b.M, NM = new THREE.Matrix3().getNormalMatrix(M);
    const u0 = (x0 + 2.6) / AT, u1 = (x0 + 31.4) / AT, vT = 1 - (y0 + 0.6) / AT, vB = 1 - (y0 + CH - 0.6) / AT;
    const uc = (x0 + 1) / AT;
    const pu0 = R(0, 0.1), pu1 = pu0 + d * 28 / AT, pv0 = 1 - (AT - 0.5) / AT, pv1 = 1 - (PAGE_Y + 0.5) / AT;
    const ph1 = pu0 + h * 28 / AT;
    const a = -t / 2, e = t / 2;
    const face = (cs, n, uv) => {
      const base = pos.length / 3, nn = n.clone().applyMatrix3(NM).normalize();
      for (let k = 0; k < 4; k++) {
        const p = cs[k].applyMatrix4(M); pos.push(p.x, p.y, p.z); nor.push(nn.x, nn.y, nn.z); uvs.push(uv[k][0], uv[k][1]);
      }
      idx.push(base, base + 1, base + 2, base, base + 2, base + 3);
    };
    face([V(a, 0, 0), V(e, 0, 0), V(e, h, 0), V(a, h, 0)], V(0, 0, 1), [[u0, vB], [u1, vB], [u1, vT], [u0, vT]]); // 背表紙
    face([V(e, 0, -d), V(a, 0, -d), V(a, h, -d), V(e, h, -d)], V(0, 0, -1), [[pu0, pv1], [pu0, pv0], [ph1, pv0], [ph1, pv1]]);
    face([V(e, 0, 0), V(e, 0, -d), V(e, h, -d), V(e, h, 0)], V(1, 0, 0), [[uc, vB], [uc, vB], [uc, vT], [uc, vT]]);
    face([V(a, 0, -d), V(a, 0, 0), V(a, h, 0), V(a, h, -d)], V(-1, 0, 0), [[uc, vB], [uc, vB], [uc, vT], [uc, vT]]);
    face([V(a, h, 0), V(e, h, 0), V(e, h, -d), V(a, h, -d)], V(0, 1, 0), [[pu0, pv0], [pu0, pv1], [pu1, pv1], [pu1, pv0]]);
    face([V(a, 0, -d), V(e, 0, -d), V(e, 0, 0), V(a, 0, 0)], V(0, -1, 0), [[pu1, pv0], [pu1, pv1], [pu0, pv1], [pu0, pv0]]);
  });
  const bg = new THREE.BufferGeometry();
  bg.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  bg.setAttribute('normal', new THREE.Float32BufferAttribute(nor, 3));
  bg.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  bg.setIndex(idx);
  const atlasTex = new THREE.CanvasTexture(atlas); atlasTex.anisotropy = 8;
  add(new THREE.Mesh(bg, new THREE.MeshStandardMaterial({ map: atlasTex, roughness: 0.72 })));

  // ================= 小物 =================
  const std = (color, o) => new THREE.MeshStandardMaterial(Object.assign({ color, roughness: 0.6 }, o || {}));

  // 観葉植物(段1の右)
  {
    const pg = new THREE.Group();
    const pot = new THREE.LatheGeometry([[0, 0], [4.2, 0], [4.5, 0.4], [5.3, 9.2], [6.0, 9.3], [6.0, 11.2], [5.6, 11.4], [5.1, 10.3], [0, 10.3]]
      .map((p) => new THREE.Vector2(p[0], p[1])), 28);
    add(new THREE.Mesh(pot, std('#b2603c', { roughness: 0.88 })), pg).position.y = 0.6;
    add(new THREE.Mesh(new THREE.CylinderGeometry(5.6, 5.0, 0.6, 28), std('#9c5233', { roughness: 0.85 })), pg).position.y = 0.3;
    const soil = add(new THREE.Mesh(new THREE.CircleGeometry(5.2, 24), std('#3b2a1e', { roughness: 1 })), pg);
    soil.rotation.x = -Math.PI / 2; soil.position.y = 10.95;
    const leafGeo = new THREE.SphereGeometry(1, 10, 8); leafGeo.scale(1.8, 0.22, 3.5); leafGeo.translate(0, 0, 3.3);
    const NL = 16, leaves = new THREE.InstancedMesh(leafGeo, std(0xffffff, { roughness: 0.5 }), NL);
    const dm = new THREE.Object3D(), greens = ['#3f7a3a', '#5c9a45', '#2f6431', '#4d8a3c', '#6aa850'];
    for (let i = 0; i < NL; i++) {
      const yaw = (i / NL) * Math.PI * 2 + R(-0.2, 0.2);
      dm.position.set(Math.sin(yaw) * 0.8, 11 + R(0, 1.5), Math.cos(yaw) * 0.8);
      dm.rotation.set(-R(0.45, 1.25), yaw, R(-0.3, 0.3), 'YXZ');
      const s = R(0.75, 1.15); dm.scale.set(s, s, s); dm.updateMatrix();
      leaves.setMatrixAt(i, dm.matrix); leaves.setColorAt(i, new THREE.Color(pick(greens)));
    }
    leaves.instanceColor.needsUpdate = true;
    add(leaves, pg);
    pg.position.set(32, bases[1], 2);
    g.add(pg);
  }

  // ブックエンド(段2の文庫の右端)
  {
    const be = new THREE.Group(), m = std('#2e4a3c', { metalness: 0.3, roughness: 0.45 });
    add(new THREE.Mesh(new THREE.BoxGeometry(0.4, 15, 10), m), be).position.set(0.2, 7.5, 0);
    add(new THREE.Mesh(new THREE.BoxGeometry(9, BE, 10), m), be).position.set(-4.5, BE / 2, 0);
    be.position.set(r2.x + 0.05, bases[2], 8);
    g.add(be);
  }

  // 置き時計(段2の空き)
  {
    const cg = new THREE.Group();
    const cv = document.createElement('canvas'); cv.width = cv.height = 256; const c = cv.getContext('2d');
    c.fillStyle = '#f3ecdc'; c.fillRect(0, 0, 256, 256);
    c.translate(128, 128); c.strokeStyle = '#2a2420';
    for (let i = 0; i < 60; i++) { c.save(); c.rotate(i * Math.PI / 30); c.lineWidth = i % 5 ? 2 : 5; c.beginPath(); c.moveTo(0, -118); c.lineTo(0, i % 5 ? -110 : -100); c.stroke(); c.restore(); }
    c.fillStyle = '#2a2420'; c.font = 'bold 30px Georgia,serif'; c.textAlign = 'center'; c.textBaseline = 'middle';
    for (let i = 1; i <= 12; i++) { const a = i * Math.PI / 6; c.fillText(String(i), Math.sin(a) * 80, -Math.cos(a) * 80); }
    c.font = '13px Georgia,serif'; c.fillText('LIBRARY', 0, 40);
    const faceTex = new THREE.CanvasTexture(cv);
    add(new THREE.Mesh(new THREE.BoxGeometry(11, 1.4, 5), std('#4a2e1c', { roughness: 0.5 })), cg).position.y = 0.7;
    const body = add(new THREE.Mesh(new THREE.CylinderGeometry(6, 6, 4, 36), std('#5a3622', { roughness: 0.45 })), cg);
    body.rotation.x = Math.PI / 2; body.position.y = 7.4;
    const bezel = add(new THREE.Mesh(new THREE.TorusGeometry(5.5, 0.45, 10, 36), std('#b8913a', { metalness: 0.45, roughness: 0.35 })), cg);
    bezel.position.set(0, 7.4, 2.0);
    const face = add(new THREE.Mesh(new THREE.CircleGeometry(5.3, 36), std(0xffffff, { map: faceTex, roughness: 0.4 })), cg);
    face.position.set(0, 7.4, 2.02);
    const handM = std('#1c1a18', { roughness: 0.4 });
    const hg = new THREE.BoxGeometry(0.45, 3, 0.1); hg.translate(0, 1.2, 0);
    const mg = new THREE.BoxGeometry(0.3, 4.3, 0.1); mg.translate(0, 1.8, 0);
    const hh = add(new THREE.Mesh(hg, handM), cg); hh.position.set(0, 7.4, 2.12); hh.rotation.z = Math.PI / 6 * 2 - 0.09; // 10時
    const mh = add(new THREE.Mesh(mg, handM), cg); mh.position.set(0, 7.4, 2.2); mh.rotation.z = -Math.PI / 6 * 2; // 10分
    cg.position.set(13, bases[2], 5); cg.rotation.y = -0.15;
    g.add(cg);
  }

  // 小さな額(段3の空き)
  {
    const fg = new THREE.Group();
    const cv = document.createElement('canvas'); cv.width = 128; cv.height = 176; const c = cv.getContext('2d');
    c.fillStyle = '#f4f0e6'; c.fillRect(0, 0, 128, 176);
    const sky = c.createLinearGradient(0, 14, 0, 110); sky.addColorStop(0, '#6f9ccc'); sky.addColorStop(1, '#f2c79a');
    c.fillStyle = sky; c.fillRect(14, 14, 100, 148);
    c.fillStyle = '#fbe7b4'; c.beginPath(); c.arc(84, 72, 10, 0, Math.PI * 2); c.fill();
    c.fillStyle = '#4c6a86'; c.beginPath(); c.moveTo(14, 112); c.lineTo(46, 70); c.lineTo(70, 98); c.lineTo(92, 80); c.lineTo(114, 104); c.lineTo(114, 162); c.lineTo(14, 162); c.fill();
    c.fillStyle = '#2f5a3e'; c.beginPath(); c.moveTo(14, 130); c.quadraticCurveTo(60, 108, 114, 126); c.lineTo(114, 162); c.lineTo(14, 162); c.fill();
    c.fillStyle = '#7fa8c4'; c.fillRect(14, 146, 100, 16);
    const fm = std('#3b2a1e', { roughness: 0.55 });
    add(new THREE.Mesh(new THREE.BoxGeometry(13, 17, 1.4), fm), fg).position.set(0, 8.5, 0);
    const ph = add(new THREE.Mesh(new THREE.PlaneGeometry(10.6, 14.6), std(0xffffff, { map: new THREE.CanvasTexture(cv), roughness: 0.35 })), fg);
    ph.position.set(0, 8.5, 0.71);
    const st = add(new THREE.Mesh(new THREE.BoxGeometry(1.2, 13, 0.4), fm), fg);
    st.position.set(0, 6.2, -3.2); st.rotation.x = 0.45;
    fg.rotation.x = -0.1;
    fg.position.set(12, bases[3], 3); fg.rotation.y = 0.12;
    g.add(fg);
  }

  // マグカップ(段3の横積みの上)
  {
    const mg = new THREE.Group(), m = std('#2f5f73', { roughness: 0.25 });
    const prof = [[0, 0], [3.5, 0], [3.8, 0.25], [3.9, 8.8], [3.85, 9.0], [3.5, 9.0], [3.45, 0.8], [0, 0.8]].map((p) => new THREE.Vector2(p[0], p[1]));
    add(new THREE.Mesh(new THREE.LatheGeometry(prof, 28), m), mg);
    const hd = add(new THREE.Mesh(new THREE.TorusGeometry(2.2, 0.5, 8, 16, Math.PI), m), mg);
    hd.rotation.z = -Math.PI / 2; hd.position.set(3.8, 4.6, 0);
    const cof = add(new THREE.Mesh(new THREE.CircleGeometry(3.45, 24), std('#3a2216', { roughness: 0.15 })), mg);
    cof.rotation.x = -Math.PI / 2; cof.position.y = 7.4;
    mg.position.set(31, stackTop3, 6); mg.rotation.y = -0.7;
    g.add(mg);
  }

  g.userData.colliders = [[-W / 2, 0, -15, W / 2, H, 15]];
  g.userData.bookCount = books.length;
  return g;
};
