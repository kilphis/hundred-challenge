// ガス灯風の街灯(1=1cm・原点=足元中心・底面 y=0・正面 +Z)
// 全高 360cm。八角の台座(幅 48cm)→ 細い鋳鉄の柱(下 径11cm・上 径8cm)→ 環状の飾り → 腕木(幅 76cm)→ 四角いランタン → とんがり屋根と先端の飾り。
// 柱は黒い塗装がはげて錆が出て、足元ほど泥はねで汚れている。ランタンのガラスは emissive の暖色。ライトは入れていない。
window.MODELS = window.MODELS || {};
window.MODELS.street_lamp = function () {
  const g = new THREE.Group();

  // ---- 乱数(毎回同じ見た目) ----
  let seed = 20261224;
  const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };

  function canvas(w, h) { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; }
  function tex(c) {
    const t = new THREE.CanvasTexture(c);
    t.wrapS = t.wrapT = THREE.RepeatWrapping;
    t.anisotropy = 4;
    return t;
  }
  // 不ぞろいな多角形のしみ(はげた塗装)。横方向は継ぎ目なく 3 回ずらして描く
  function blob(ctx, W, cx, cy, rx, ry, fill, stroke, lw) {
    const n = 11, pts = [];
    for (let i = 0; i < n; i++) {
      const a = i / n * Math.PI * 2, k = 0.55 + rnd() * 0.6;
      pts.push([Math.cos(a) * rx * k, Math.sin(a) * ry * k]);
    }
    [-W, 0, W].forEach(function (ox) {
      ctx.beginPath();
      pts.forEach(function (p, i) { if (i) ctx.lineTo(cx + ox + p[0], cy + p[1]); else ctx.moveTo(cx + ox + p[0], cy + p[1]); });
      ctx.closePath();
      if (fill) { ctx.fillStyle = fill; ctx.fill(); }
      if (stroke) { ctx.strokeStyle = stroke; ctx.lineWidth = lw || 1; ctx.stroke(); }
    });
  }

  // ---- 黒い鋳鉄の塗装: 色・粗さ/金属(G=粗さ B=金属)・凹凸 の 3 枚 ----
  // sx,sy = 1cm あたりの px。n = はげの数。dirt = 足元(絵の下側)の汚れの強さ
  function makePaint(W, H, sx, sy, n, dirt) {
    const c = canvas(W, H), x = c.getContext('2d');
    const m = canvas(W, H), y = m.getContext('2d');
    const b = canvas(W, H), z = b.getContext('2d');
    x.fillStyle = '#5a5b66'; x.fillRect(0, 0, W, H);
    y.fillStyle = 'rgb(0,115,85)'; y.fillRect(0, 0, W, H);
    z.fillStyle = 'rgb(170,170,170)'; z.fillRect(0, 0, W, H);
    // 塗装のムラ(細かい明暗)
    for (let i = 0; i < W * H / 260; i++) {
      const px = rnd() * W, py = rnd() * H, s = 1 + rnd() * 3, l = rnd() < 0.5;
      x.fillStyle = l ? 'rgba(120,122,135,' + (0.04 + rnd() * 0.07) + ')' : 'rgba(10,10,14,' + (0.06 + rnd() * 0.1) + ')';
      x.fillRect(px, py, s, s * 2);
    }
    // 雨だれのすじ(縦)
    for (let i = 0; i < W / 5; i++) {
      const px = rnd() * W, py = rnd() * H, len = H * (0.08 + rnd() * 0.3);
      x.fillStyle = 'rgba(8,8,10,' + (0.07 + rnd() * 0.1) + ')';
      x.fillRect(px, py, 1 + rnd() * 2, len);
    }
    // 光沢のすじ(鋳鉄の肌の照り)
    for (let i = 0; i < W / 14; i++) {
      x.fillStyle = 'rgba(150,152,170,' + (0.05 + rnd() * 0.06) + ')';
      x.fillRect(rnd() * W, rnd() * H, 1, H * (0.05 + rnd() * 0.15));
    }
    // 塗装のはげ: 錆の地 → 中に濃い錆 → 縁に下地の灰色。足元ほど多い
    for (let i = 0; i < n; i++) {
      const px = rnd() * W, py = H * (1 - Math.pow(rnd(), 1.7));
      const R = 0.7 + rnd() * rnd() * 6;                 // cm
      const rx = R * sx, ry = R * sy * (1 + rnd() * 1.2);   // 縦にやや長い
      const s0 = rnd();
      blob(x, W, px, py, rx * 1.25, ry * 1.25, null, 'rgba(120,118,112,0.55)', 1);
      // 三つを同じ形で重ねたいので乱数の状態を戻して描く
      const sv = seed;
      blob(x, W, px, py, rx, ry, s0 < 0.6 ? '#7a4524' : '#5a5650', null);
      seed = sv; blob(y, W, px, py, rx, ry, 'rgb(0,225,25)', null);
      seed = sv; blob(z, W, px, py, rx, ry, 'rgb(70,70,70)', null);
      if (s0 < 0.6 && R > 1.2) {
        blob(x, W, px + rx * 0.1, py + ry * 0.1, rx * 0.55, ry * 0.55, '#4a2814', null);
        blob(x, W, px - rx * 0.2, py - ry * 0.2, rx * 0.3, ry * 0.3, '#a0602c', null);
      }
    }
    // 錆の筋(はげた所から下へ流れる)
    for (let i = 0; i < n * 0.6; i++) {
      const px = rnd() * W, py = H * (1 - Math.pow(rnd(), 1.5));
      x.fillStyle = 'rgba(110,60,28,' + (0.12 + rnd() * 0.15) + ')';
      x.fillRect(px, py, 1 + rnd() * 2, 10 + rnd() * H * 0.1);
    }
    // 足元の泥はね・排気の煤: 下ほど黒く茶色く
    if (dirt > 0) {
      const gr = x.createLinearGradient(0, H, 0, H * (1 - 0.3 * dirt));
      gr.addColorStop(0, 'rgba(34,26,18,' + (0.85 * dirt).toFixed(2) + ')');
      gr.addColorStop(1, 'rgba(34,26,18,0)');
      x.fillStyle = gr; x.fillRect(0, 0, W, H);
      for (let i = 0; i < 380 * dirt; i++) {
        const px = rnd() * W, py = H - Math.pow(rnd(), 2.2) * H * 0.35 * dirt, s = 1 + rnd() * 2.5;
        x.fillStyle = 'rgba(40,30,20,' + (0.25 + rnd() * 0.4) + ')';
        x.fillRect(px, py, s, s);
      }
      // 煤けた所は粗く(照りが消える)
      const gy = y.createLinearGradient(0, H, 0, H * (1 - 0.3 * dirt));
      gy.addColorStop(0, 'rgba(0,230,20,0.55)'); gy.addColorStop(1, 'rgba(0,230,20,0)');
      y.fillStyle = gy; y.fillRect(0, 0, W, H);
    }
    return { map: tex(c), rm: tex(m), bump: tex(b) };
  }
  function ironMat(p, extra) {
    const o = { map: p.map, roughnessMap: p.rm, metalnessMap: p.rm, roughness: 1, metalness: 1, bumpMap: p.bump, bumpScale: 1.2 };
    for (const k in extra) o[k] = extra[k];
    return new THREE.MeshStandardMaterial(o);
  }

  const shaftMat = ironMat(makePaint(512, 1024, 17, 4.06, 95, 1.0));
  const baseMat = ironMat(makePaint(512, 512, 8, 8, 44, 1.0), { flatShading: true });
  const decoMat = ironMat(makePaint(256, 256, 8, 8, 16, 0.0));
  const brassMat = new THREE.MeshStandardMaterial({ color: 0xc9a24c, metalness: 0.6, roughness: 0.35 });

  // ---- ランタンのガラス: 暖色に光る。上の方に煤、ところどころ指のあと ----
  function makeGlass() {
    const W = 256, H = 256, c = canvas(W, H), x = c.getContext('2d');
    x.fillStyle = '#ffe9c0'; x.fillRect(0, 0, W, H);
    const gr = x.createRadialGradient(W / 2, H * 0.6, 10, W / 2, H * 0.6, H * 0.7);
    gr.addColorStop(0, 'rgba(255,250,225,0.9)'); gr.addColorStop(1, 'rgba(255,200,120,0)');
    x.fillStyle = gr; x.fillRect(0, 0, W, H);
    const gs = x.createLinearGradient(0, 0, 0, H * 0.4);
    gs.addColorStop(0, 'rgba(70,50,30,0.55)'); gs.addColorStop(1, 'rgba(70,50,30,0)');
    x.fillStyle = gs; x.fillRect(0, 0, W, H);
    for (let i = 0; i < 90; i++) {
      x.fillStyle = 'rgba(90,70,50,' + (0.05 + rnd() * 0.12) + ')';
      x.beginPath(); x.arc(rnd() * W, rnd() * H, 1 + rnd() * 6, 0, 7); x.fill();
    }
    for (let i = 0; i < 30; i++) {
      x.fillStyle = 'rgba(80,60,40,' + (0.05 + rnd() * 0.1) + ')';
      x.fillRect(rnd() * W, rnd() * H * 0.7, 1, 20 + rnd() * 70);
    }
    const t = new THREE.CanvasTexture(c); t.anisotropy = 4; return t;
  }
  const glassMat = new THREE.MeshStandardMaterial({
    map: makeGlass(), color: 0xffffff, emissive: 0xff9c33, emissiveIntensity: 0.85,
    roughness: 0.15, metalness: 0, transparent: true, opacity: 0.6, side: THREE.DoubleSide, depthWrite: false
  });
  const flameMat = new THREE.MeshStandardMaterial({ color: 0xfff0c8, emissive: 0xffd27a, emissiveIntensity: 1.6, roughness: 0.6 });

  function add(geo, mat, x, y, z) {
    const m = new THREE.Mesh(geo, mat);
    m.position.set(x || 0, y || 0, z || 0);
    m.castShadow = true; m.receiveShadow = true;
    g.add(m); return m;
  }
  const SQ = Math.SQRT2;
  // 四角い錐台(下の半幅 w0・上の半幅 w1・高さ h)。底面中心が y0
  function frustum(w0, w1, h, y0, mat, open) {
    const geo = new THREE.CylinderGeometry(w1 * SQ, w0 * SQ, h, 4, 1, !!open);
    geo.rotateY(Math.PI / 4);
    return add(geo, mat, 0, y0 + h / 2, 0);
  }

  // ---- 台座: 八角の段々 ----
  const prof = [[0, 0], [24, 0], [24, 5], [22.5, 7], [22.5, 8.5], [20, 10], [20, 13], [16, 15], [12.5, 19], [10.5, 26],
    [12.5, 29], [14, 33], [12.5, 37], [9, 41], [7.2, 45], [6.8, 50], [0, 50]].map(function (p) { return new THREE.Vector2(p[0], p[1]); });
  add(new THREE.LatheGeometry(prof, 8, Math.PI / 8, Math.PI * 2), baseMat);
  // 台座のとちゅうの飾り帯
  add(new THREE.CylinderGeometry(20.5, 21.5, 2.5, 8).rotateY(Math.PI / 8), baseMat, 0, 11.2, 0);

  // ---- 柱 ----
  const shaftBottom = 48, shaftTop = 302;
  add(new THREE.CylinderGeometry(4.0, 5.5, shaftTop - shaftBottom, 24, 1), shaftMat, 0, (shaftBottom + shaftTop) / 2, 0);

  // 環状の飾り(平たい円盤 + ビード)。r は柱の半径に合わせる
  function shaftR(y) { return 5.5 - (y - shaftBottom) / (shaftTop - shaftBottom) * 1.5; }
  function ring(y, wide) {
    const r = shaftR(y);
    add(new THREE.CylinderGeometry(r + wide, r + wide * 1.1, 1.8, 20), decoMat, 0, y, 0);
    add(new THREE.TorusGeometry(r + wide, 0.9, 8, 24).rotateX(Math.PI / 2), decoMat, 0, y + 1.5, 0);
    add(new THREE.TorusGeometry(r + wide, 0.9, 8, 24).rotateX(Math.PI / 2), decoMat, 0, y - 1.5, 0);
  }
  ring(54, 2.6);
  ring(130, 1.8);
  ring(200, 1.8);
  ring(236, 1.4);
  // 柱の中ほどの太い節(平たい玉)
  const knot = add(new THREE.SphereGeometry(1, 16, 10), decoMat, 0, 165, 0);
  knot.scale.set(shaftR(165) + 2.4, 3.4, shaftR(165) + 2.4);

  // ---- 腕木(梯子を掛ける横木): 柱を貫いて左右に張り出し、渦巻きの支え ----
  const barY = 258;
  add(new THREE.CylinderGeometry(6.4, 6.4, 4, 18), decoMat, 0, barY, 0);
  const bar = add(new THREE.CylinderGeometry(1.2, 1.2, 76, 10), decoMat, 0, barY, 0);
  bar.rotation.z = Math.PI / 2;
  [-1, 1].forEach(function (s) {
    add(new THREE.SphereGeometry(2.6, 14, 10), decoMat, s * 38, barY, 0);
    add(new THREE.CylinderGeometry(0.7, 0.7, 4, 8), decoMat, s * 35, barY, 0).rotation.z = Math.PI / 2;
    // 渦巻きの支え(柱の少し下から腕木へ四分円)
    const br = add(new THREE.TorusGeometry(20, 1.0, 6, 18, Math.PI / 2), decoMat, s * 25, barY - 20, 0);
    br.rotation.z = s > 0 ? Math.PI / 2 : 0;
    // 先端の巻き(小さな渦)
    const cu = add(new THREE.TorusGeometry(5, 0.8, 6, 14, Math.PI * 1.5), decoMat, s * 25, barY - 24, 0);
    cu.rotation.z = s > 0 ? Math.PI : -Math.PI / 2;
    cu.position.x = s * 8; cu.position.y = barY - 14;
  });

  // ---- 柱の頭: ランタンを受ける台座 ----
  const capProf = [[0, 296], [4.4, 296], [4.6, 300], [8.5, 301], [10, 303.5], [7.5, 305.5], [6, 307], [8, 308], [13, 308.6], [14, 310], [0, 310]]
    .map(function (p) { return new THREE.Vector2(p[0], p[1]); });
  add(new THREE.LatheGeometry(capProf, 20), decoMat);
  add(new THREE.TorusGeometry(5.2, 0.9, 8, 20).rotateX(Math.PI / 2), brassMat, 0, 299.2, 0);

  // ---- ランタン ----
  const yb = 310, yt = 340, wb = 11, wt = 15;       // ガラスの下端・上端の高さと半幅
  frustum(14, 14, 2.6, yb - 0.4, decoMat);          // 下の受け板(四角)
  frustum(wb, wt, yt - yb, yb + 2.2, glassMat, true); // ガラス(四方)
  const gy0 = yb + 2.2, gy1 = yt + 2.2;             // ガラス上端まで 2.2 持ち上げたぶん
  // 骨組み: 四隅の斜めの柱
  [[-1, -1], [1, -1], [-1, 1], [1, 1]].forEach(function (s) {
    const a = new THREE.Vector3(s[0] * wb, gy0, s[1] * wb), b = new THREE.Vector3(s[0] * wt, gy1, s[1] * wt);
    const d = b.clone().sub(a), len = d.length();
    const post = add(new THREE.BoxGeometry(1.5, len, 1.5), decoMat, (a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2);
    post.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), d.normalize());
  });
  // 下の枠・上の枠(四辺)
  [[gy0, wb], [gy1, wt]].forEach(function (p) {
    const y = p[0], w = p[1], L = w * 2 + 1.5;
    add(new THREE.BoxGeometry(L, 1.6, 1.6), decoMat, 0, y, w);
    add(new THREE.BoxGeometry(L, 1.6, 1.6), decoMat, 0, y, -w);
    add(new THREE.BoxGeometry(1.6, 1.6, L), decoMat, w, y, 0);
    add(new THREE.BoxGeometry(1.6, 1.6, L), decoMat, -w, y, 0);
  });
  // 中のバーナーと炎(ガス灯のマントル)
  add(new THREE.CylinderGeometry(2.2, 3.2, 5, 12), brassMat, 0, yb + 5, 0);
  const flame = add(new THREE.SphereGeometry(1, 14, 12), flameMat, 0, yb + 17, 0);
  flame.scale.set(3.4, 6.5, 3.4);
  flame.renderOrder = -1;

  // ---- 屋根: とんがり四角錐 + 軒 + 先端の飾り ----
  const yr = gy1 + 0.8;                              // 軒の下端 ≒ 342.2
  frustum(19.5, 19.5, 1.6, yr - 0.8, decoMat);       // 軒の縁
  frustum(18, 3, 10.5, yr + 0.8, decoMat);           // 屋根
  // 屋根の稜線(四隅の細い飾り)
  [[-1, -1], [1, -1], [-1, 1], [1, 1]].forEach(function (s) {
    const a = new THREE.Vector3(s[0] * 18, yr + 0.8, s[1] * 18), b = new THREE.Vector3(s[0] * 3, yr + 11.3, s[1] * 3);
    const d = b.clone().sub(a), len = d.length();
    const rib = add(new THREE.BoxGeometry(1.1, len, 1.1), brassMat, (a.x + b.x) / 2 + s[0] * 0.5, (a.y + b.y) / 2 + 0.3, (a.z + b.z) / 2 + s[1] * 0.5);
    rib.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), d.normalize());
  });
  const peak = yr + 11.3;                            // ≒ 353.5
  add(new THREE.CylinderGeometry(3.4, 4.2, 1.2, 12), brassMat, 0, peak + 0.4, 0);
  add(new THREE.SphereGeometry(2.3, 14, 10), brassMat, 0, peak + 2.6, 0);
  add(new THREE.ConeGeometry(1.1, 360 - (peak + 4.6), 10), brassMat, 0, peak + 4.6 + (360 - (peak + 4.6)) / 2, 0);

  g.userData.colliders = [[-24, 0, -24, 24, 12, 24], [-7, 0, -7, 7, 360, 7]];
  return g;
};
