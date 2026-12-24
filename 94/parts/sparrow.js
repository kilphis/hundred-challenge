// すずめ(ニュウナイスズメ風)。止まって少し首をかしげ、尾羽は少し下がる。全長 14cm(くちばし先〜尾羽先)。
// 1=1cm、原点=足元中心(足の裏が y=0)、+Z が正面。羽毛の質感は CanvasTexture を1ピクセルずつ描く。
window.MODELS = window.MODELS || {};
window.MODELS.sparrow = function () {
  const TAU = Math.PI * 2;
  const g = new THREE.Group();

  // ---------- 小道具 ----------
  const mod = (a, m) => ((a % m) + m) % m;
  function hash(i, j, s) {
    let n = (Math.imul(i, 374761393) + Math.imul(j, 668265263) + Math.imul(s, 1442695041)) | 0;
    n = Math.imul(n ^ (n >>> 13), 1274126177); n ^= n >>> 16;
    return (n >>> 0) / 4294967296;
  }
  // x 方向に周期 px で繰り返す値ノイズ(巻きつけても継ぎ目が出ない)
  function vn(x, y, px, s) {
    const xi = Math.floor(x), yi = Math.floor(y);
    let fx = x - xi, fy = y - yi; fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy);
    const a = hash(mod(xi, px), yi, s), b = hash(mod(xi + 1, px), yi, s);
    const c = hash(mod(xi, px), yi + 1, s), d = hash(mod(xi + 1, px), yi + 1, s);
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy;
  }
  const nz = (u, v, fu, fv, s) => vn(u * fu, v * fv, fu, s);
  const sst = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
  const mix = (A, B, t) => [A[0] + (B[0] - A[0]) * t, A[1] + (B[1] - A[1]) * t, A[2] + (B[2] - A[2]) * t];
  const angD = (a, b) => Math.abs(mod(a - b + Math.PI, TAU) - Math.PI);

  // fn(u,v)->[r,g,b]。v=1 が画像の上端
  function paint(w, h, fn) {
    const c = document.createElement('canvas'); c.width = w; c.height = h;
    const x = c.getContext('2d'); const im = x.createImageData(w, h);
    for (let py = 0; py < h; py++) {
      const v = 1 - (py + 0.5) / h;
      for (let px = 0; px < w; px++) {
        const col = fn((px + 0.5) / w, v), k = (py * w + px) * 4;
        im.data[k] = col[0]; im.data[k + 1] = col[1]; im.data[k + 2] = col[2]; im.data[k + 3] = 255;
      }
    }
    x.putImageData(im, 0, 0); return c;
  }
  // うろこ状の羽の重なり(幅 w を cw で割り切れる値にすると継ぎ目が出ない)
  function scallops(c, cw, ch, col, lw, alpha) {
    const x = c.getContext('2d'); x.strokeStyle = col; x.lineWidth = lw; x.globalAlpha = alpha;
    for (let r = 0; r * ch < c.height + ch; r++) {
      for (let k = -1; k * cw < c.width + cw; k++) {
        const cx = k * cw + (r % 2 ? cw / 2 : 0), cy = r * ch;
        x.beginPath(); x.arc(cx, cy, cw * 0.58, 0.12 * Math.PI, 0.88 * Math.PI); x.stroke();
      }
    }
    x.globalAlpha = 1;
  }
  function bumpOf(w, h, cw, ch) {
    const c = document.createElement('canvas'); c.width = w; c.height = h;
    const x = c.getContext('2d'); x.fillStyle = '#707070'; x.fillRect(0, 0, w, h);
    scallops(c, cw, ch, '#ffffff', 2.0, 0.55); return c;
  }
  function tex(c, wrapU) {
    const t = new THREE.CanvasTexture(c); t.anisotropy = 4;
    if (wrapU) t.wrapS = THREE.RepeatWrapping;
    return t;
  }
  // 頂点の共有位置で法線を平均(球の継ぎ目の影の筋を消す)
  function smooth(geo) {
    geo.computeVertexNormals();
    const p = geo.attributes.position, n = geo.attributes.normal, m = new Map();
    const key = i => Math.round(p.getX(i) * 500) + ',' + Math.round(p.getY(i) * 500) + ',' + Math.round(p.getZ(i) * 500);
    for (let i = 0; i < p.count; i++) {
      const k = key(i), a = m.get(k) || [0, 0, 0];
      a[0] += n.getX(i); a[1] += n.getY(i); a[2] += n.getZ(i); m.set(k, a);
    }
    for (let i = 0; i < p.count; i++) {
      const a = m.get(key(i)), l = Math.hypot(a[0], a[1], a[2]) || 1;
      n.setXYZ(i, a[0] / l, a[1] / l, a[2] / l);
    }
    return geo;
  }
  // 極を Z 軸(前後)に向けた楕円体。u=0 が左脇、0.25 が腹の真下、0.5 が右脇、0.75 が背中の真上。v=1 が前端
  function ell(rx, ry, rz, ws, hs, deform, uvFn) {
    const geo = new THREE.SphereGeometry(1, ws, hs); geo.rotateX(Math.PI / 2);
    const p = geo.attributes.position, uv = geo.attributes.uv;
    for (let i = 0; i < p.count; i++) {
      const x = p.getX(i), y = p.getY(i), z = p.getZ(i);
      const d = deform ? deform(x, y, z) : [1, 1];
      if (uvFn) { const q = uvFn(x, y, z); uv.setXY(i, q[0], q[1]); }
      p.setXYZ(i, x * rx * d[0], y * ry * d[1], z * rz);
    }
    return smooth(geo);
  }
  function limb(a, b, r1, r2, mat) {
    const A = new THREE.Vector3(a[0], a[1], a[2]), B = new THREE.Vector3(b[0], b[1], b[2]);
    const dir = B.clone().sub(A), len = dir.length();
    const m = new THREE.Mesh(new THREE.CylinderGeometry(r2, r1, len, 8, 1), mat);
    m.position.copy(A.clone().add(B).multiplyScalar(0.5));
    m.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), dir.normalize());
    return m;
  }

  // ---------- 色 ----------
  const CHEST = [138, 76, 38], WHITE = [238, 232, 218];

  // 胴: 背=茶に黒い縞、脇=薄い茶、腹=灰色
  const bodyCv = paint(512, 256, (u, v) => {
    const h = -Math.sin(u * TAU);
    const n1 = nz(u, v, 6, 5, 1) - 0.5, n2 = nz(u, v, 24, 16, 2) - 0.5, fine = nz(u, v, 128, 64, 3) - 0.5;
    const hh = h + n1 * 0.35;
    let col = mix([192, 188, 178], [186, 154, 114], sst(-0.5, -0.05, hh));
    const back = mix([128, 84, 50], [150, 112, 70], sst(0.5, 0.2, v) * 0.7);
    col = mix(col, back, sst(0.12, 0.55, hh));
    // 黒い縦縞(背に、前後方向へ細長く)
    const sm = nz(u, v, 40, 4, 4);
    const streak = sst(0.52, 0.6, sm) * sst(0.25, 0.55, hh) * sst(0.14, 0.34, v);
    const halo = sst(0.42, 0.52, sm) * sst(0.25, 0.55, hh) * sst(0.14, 0.34, v);
    col = mix(col, [190, 152, 104], halo * 0.5);
    col = mix(col, [34, 22, 15], streak * 0.92);
    for (let i = 0; i < 3; i++) col[i] += fine * 26 + n2 * 14;
    return col;
  });
  scallops(bodyCv, 16, 11, 'rgba(40,26,16,1)', 1.0, 0.13);
  const bodyMat = new THREE.MeshStandardMaterial({
    map: tex(bodyCv, true), bumpMap: tex(bumpOf(512, 256, 16, 11), true), bumpScale: 0.4, roughness: 0.92, metalness: 0
  });

  // 頭: 栗色の頭頂、白い頬に黒い斑点、のどに小さな黒
  const headCv = paint(512, 256, (u, v) => {
    const phi = u * TAU, h = -Math.sin(phi);
    const n1 = nz(u, v, 6, 5, 11) - 0.5, n2 = nz(u, v, 24, 16, 12) - 0.5, fine = nz(u, v, 128, 64, 13) - 0.5;
    const crown = sst(0.12, 0.45, h + n1 * 0.32);
    let col = mix(WHITE, [CHEST[0] + n2 * 30, CHEST[1] + n2 * 18, CHEST[2] + n2 * 10], crown);
    // 頬の下は灰色がかる
    col = mix(col, [204, 198, 186], sst(-0.15, -0.7, h) * (1 - crown));
    // のどの黒
    const da = angD(phi, Math.PI / 2);
    const bib = (1 - sst(0.42, 0.7, da + n1 * 0.3)) * sst(0.52, 0.6, v + n2 * 0.1) * (1 - sst(0.93, 0.99, v));
    col = mix(col, [26, 19, 15], bib * 0.95);
    // 頬の黒斑(左右)
    const ang = Math.min(angD(phi, 0.12), angD(phi, Math.PI - 0.12));
    const dd = Math.sqrt((ang / 0.34) * (ang / 0.34) + ((v - 0.4) / 0.11) * ((v - 0.4) / 0.11)) + n2 * 0.35;
    col = mix(col, [28, 20, 16], (1 - sst(0.7, 1.0, dd)) * 0.96);
    for (let i = 0; i < 3; i++) col[i] += fine * 24;
    return col;
  });
  scallops(headCv, 16, 11, 'rgba(60,40,24,1)', 0.9, 0.1);
  const headMat = new THREE.MeshStandardMaterial({
    map: tex(headCv, true), bumpMap: tex(bumpOf(512, 256, 16, 11), true), bumpScale: 0.3, roughness: 0.92, metalness: 0
  });

  // 翼: 栗色の雨覆い、黒い帯と白い翼帯、縁の淡い風切羽
  const wingCv = paint(512, 256, (u, v) => {
    const nA = vn(u * 22, v * 12, 4096, 5), nB = vn(u * 90, v * 50, 4096, 6);
    let col = [88, 58, 38];
    const fl = (v * 12 - u * 2.2) - Math.floor(v * 12 - u * 2.2);
    col = mix(col, [178, 140, 94], sst(0.78, 0.94, fl) * (1 - sst(0.45, 0.6, v)) * 0.6);
    const cov = sst(0.5, 0.58, v + (nA - 0.5) * 0.06);
    col = mix(col, [140, 78, 36], cov);
    col = mix(col, [38, 25, 18], cov * sst(0.62, 0.7, nA) * sst(0.55, 0.8, v) * 0.85);
    const inU = sst(0.1, 0.2, u) * (1 - sst(0.93, 0.99, u));
    const band = 1 - sst(0.0, 1, Math.abs(v - (0.56 + 0.05 * (u - 0.5))) / 0.035);
    col = mix(col, [30, 20, 15], band * inU * 0.9);
    const bar1 = 1 - sst(0.0, 1, Math.abs(v - (0.47 + 0.05 * (u - 0.5))) / 0.03);
    const bar2 = 1 - sst(0.0, 1, Math.abs(v - (0.39 + 0.04 * (u - 0.5))) / 0.025);
    col = mix(col, [232, 220, 190], Math.max(bar1, bar2 * 0.85) * inU);
    col = mix(col, [46, 34, 28], 1 - sst(0.04, 0.2, u));
    col = mix(col, [150, 126, 100], 1 - sst(0.06, 0.16, v));
    for (let i = 0; i < 3; i++) col[i] += (nB - 0.5) * 30;
    return col;
  });
  scallops(wingCv, 14, 10, 'rgba(30,20,12,1)', 0.9, 0.12);
  const wingMat = new THREE.MeshStandardMaterial({
    map: tex(wingCv, false), bumpMap: tex(bumpOf(512, 256, 14, 10), false), bumpScale: 0.3, roughness: 0.9, metalness: 0
  });

  // 尾羽: 先が v=1(上面)。羽ごとの軸と淡い縁
  function tailTex(flip) {
    return tex(paint(128, 256, (u, v) => {
      const vv = flip ? 1 - v : v;
      const f = u * 5 - Math.floor(u * 5);
      const n = vn(u * 30, vv * 60, 4096, 7);
      let col = flip ? [128, 108, 90] : [98, 70, 48];
      col = mix(col, [176, 146, 108], sst(0.86, 1.0, f) * 0.7 + sst(0.0, 0.07, f) * 0.5);
      col = mix(col, [58, 40, 28], (1 - sst(0.0, 0.05, Math.abs(f - 0.5))) * 0.8 * (flip ? 0.4 : 1));
      col = mix(col, [168, 140, 104], sst(0.94, 1.0, vv) * 0.55);
      col = mix(col, [60, 44, 34], (1 - sst(0.0, 0.25, vv)) * 0.4);
      for (let i = 0; i < 3; i++) col[i] += (n - 0.5) * 26;
      return col;
    }), false);
  }
  const tailTop = new THREE.MeshStandardMaterial({ map: tailTex(false), roughness: 0.9 });
  const tailBot = new THREE.MeshStandardMaterial({ map: tailTex(true), roughness: 0.9 });
  const tailSide = new THREE.MeshStandardMaterial({ color: '#6b4c34', roughness: 0.9 });

  const beakU = new THREE.MeshStandardMaterial({ color: '#4a423b', roughness: 0.38, metalness: 0.05 });
  const beakL = new THREE.MeshStandardMaterial({ color: '#8a7864', roughness: 0.4, metalness: 0.05 });
  const eyeMat = new THREE.MeshStandardMaterial({ color: '#0a0706', roughness: 0.1, metalness: 0.2 });
  const glint = new THREE.MeshStandardMaterial({ color: '#ffffff', emissive: '#ffffff', emissiveIntensity: 0.9, roughness: 0.3 });
  const legMat = new THREE.MeshStandardMaterial({ color: '#b58a70', roughness: 0.65 });
  const clawMat = new THREE.MeshStandardMaterial({ color: '#4a3d33', roughness: 0.5 });
  const thighMat = new THREE.MeshStandardMaterial({ color: '#b3aea2', roughness: 0.95 });

  // ---------- 鳥の本体(胴の中心が原点、前=+Z、あとで前上がりに傾ける) ----------
  const bird = new THREE.Group();

  const body = new THREE.Mesh(ell(2.55, 2.7, 4.0, 48, 32, (x, y, z) => {
    const f = z < 0 ? 1 - 0.34 * (-z) : 1;
    return [f, f * (y < 0 ? 1 : 1)];
  }), bodyMat);
  bird.add(body);

  // 首まわり(胴と頭をなめらかにつなぐ)
  const neck = new THREE.Mesh(ell(1.95, 1.9, 1.6, 32, 20), bodyMat);
  neck.position.set(0, 0.55, 2.4); bird.add(neck);

  // 頭(首をかしげる: 前向きの軸まわりにロール、少し横を向く)
  const head = new THREE.Group();
  head.position.set(0, 1.45, 3.05); head.rotation.z = 0.3; head.rotation.y = 0.2; head.rotation.x = 0.04;
  const skull = new THREE.Mesh(ell(1.8, 1.75, 1.85, 40, 28), headMat);
  head.add(skull);
  // くちばし(太く短い。上が黒っぽく、下は淡い)
  const upper = new THREE.Mesh(new THREE.ConeGeometry(0.62, 1.4, 16), beakU);
  upper.geometry.rotateX(Math.PI / 2); upper.scale.set(0.95, 1.25, 1); upper.position.set(0, -0.12, 2.05);
  const lower = new THREE.Mesh(new THREE.ConeGeometry(0.5, 1.15, 14), beakL);
  lower.geometry.rotateX(Math.PI / 2); lower.scale.set(0.9, 0.95, 1); lower.position.set(0, -0.5, 1.95);
  head.add(upper, lower);
  // 目(小さく黒く、つや)
  for (const s of [-1, 1]) {
    const eg = new THREE.Group(); eg.position.set(s * 1.4, 0.45, 1.02);
    const e = new THREE.Mesh(new THREE.SphereGeometry(0.31, 14, 10), eyeMat);
    const gl = new THREE.Mesh(new THREE.SphereGeometry(0.07, 8, 6), glint);
    gl.position.set(s * 0.17, 0.15, 0.15);
    eg.add(e, gl); head.add(eg);
  }
  bird.add(head);

  // 翼(たたんで、先が尾羽の根もとにかぶさる)
  for (const s of [-1, 1]) {
    const geo = ell(0.66, 1.9, 3.1, 36, 24, (x, y, z) => {
      const f = z < 0 ? 1 - 0.55 * (-z) : 1 - 0.15 * z;
      return [f, f];
    }, (x, y, z) => [z * 0.5 + 0.5, y * 0.5 + 0.5]);
    const w = new THREE.Mesh(geo, wingMat);
    w.position.set(s * 2.2, 0.35, -1.0); w.rotation.y = -s * 0.1; w.rotation.x = -0.03;
    bird.add(w);
  }

  // 尾羽(やや下がる)。先が少しへこむ
  const tailPivot = new THREE.Group(); tailPivot.position.set(0, -0.45, -3.0); tailPivot.rotation.x = -0.12;
  const tg = new THREE.BoxGeometry(2.3, 0.3, 6.0, 6, 1, 10);
  const tp = tg.attributes.position;
  for (let i = 0; i < tp.count; i++) {
    const x = tp.getX(i), z = tp.getZ(i);
    const t = (3.0 - z) / 6.0, xn = x / 1.15;
    const wdt = 0.7 + 0.3 * Math.min(1, t * 1.6) - 0.1 * sst(0.8, 1, t);
    tp.setX(i, x * wdt);
    tp.setZ(i, z + 0.4 * sst(0.8, 1, t) * (1 - Math.abs(xn)) * (1 - Math.abs(xn)));
  }
  tg.computeVertexNormals();
  const tail = new THREE.Mesh(tg, [tailSide, tailSide, tailTop, tailBot, tailSide, tailSide]);
  tail.position.set(0, 0, -3.0); tailPivot.add(tail); bird.add(tailPivot);

  bird.position.set(0, 4.3, 0.1); bird.rotation.x = -0.3;
  g.add(bird);

  // ---------- 脚(世界座標。足の裏が y=0) ----------
  for (const s of [-1, 1]) {
    const fx = s * 1.2, fz = 0.45;
    const th = new THREE.Mesh(ell(0.7, 0.9, 0.9, 14, 10), thighMat); th.position.set(s * 1.4, 3.7, fz - 0.1); g.add(th);
    g.add(limb([fx, 0.14, fz], [fx, 3.8, fz - 0.1], 0.15, 0.17, legMat));
    // 前向きの指3本と後ろ向きの指1本。それぞれ先に爪
    const toes = [[-0.42, 1.15], [0, 1.3], [0.42, 1.15], [Math.PI, 0.95]];
    for (const tdef of toes) {
      const ang = tdef[0], L = tdef[1], dx = Math.sin(ang), dz = Math.cos(ang);
      const e = [fx + dx * L, 0.13, fz + dz * L];
      g.add(limb([fx, 0.13, fz], e, 0.13, 0.1, legMat));
      g.add(limb(e, [e[0] + dx * 0.4, 0.04, e[2] + dz * 0.4], 0.1, 0.02, clawMat));
    }
    const knob = new THREE.Mesh(new THREE.SphereGeometry(0.17, 8, 6), legMat); knob.position.set(fx, 0.14, fz); g.add(knob);
  }

  g.traverse(o => { if (o.isMesh) { o.castShadow = true; o.receiveShadow = true; } });
  g.userData.colliders = [[-3, 0, -8, 3, 9.5, 6]];
  return g;
};
