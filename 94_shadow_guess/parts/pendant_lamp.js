// 真鍮のペンダントライト(1=1cm・原点=シェード下端の中心・底面 y=0・正面 +Z)
// シェード径 30cm・高さ約 19cm。コードは上へ伸びて y=100 の天井の取付けカップ(径 13cm)まで。全高 100cm。
// 外は磨きムラのある真鍮、内側は白、中に emissive の電球(ほんのり黄色)。ライトは入れていない。
window.MODELS = window.MODELS || {};
window.MODELS.pendant_lamp = function () {
  const g = new THREE.Group();

  // ---- 乱数(毎回同じ見た目) ----
  let seed = 12241204;
  const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };

  function canvas(w, h) { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; }
  function tex(c, rx, ry) {
    const t = new THREE.CanvasTexture(c);
    t.wrapS = t.wrapT = THREE.RepeatWrapping;
    if (rx) t.repeat.set(rx, ry);
    t.anisotropy = 4;
    return t;
  }
  // 横(u)方向に継ぎ目なく塗る: 3 回ずらして描く
  function wrapDraw(W, px, fn) { fn(px - W); fn(px); fn(px + W); }

  // ---- 真鍮: 色の絵と、磨きの粗さの絵(白いほど粗い=曇っている) ----
  function makeBrass(W, H) {
    const c = canvas(W, H), x = c.getContext('2d');
    const r = canvas(W, H), y = r.getContext('2d');
    x.fillStyle = '#d9b25a'; x.fillRect(0, 0, W, H);
    y.fillStyle = 'rgb(86,86,86)'; y.fillRect(0, 0, W, H);
    // 大きな磨きムラ(明るい所・渋い所のまだら)
    for (let i = 0; i < 46; i++) {
      const px = rnd() * W, py = rnd() * H, rad = 40 + rnd() * 150;
      const light = rnd() < 0.5;
      wrapDraw(W, px, function (qx) {
        const gr = x.createRadialGradient(qx, py, 0, qx, py, rad);
        const col = light ? '255,232,150' : '150,104,40';
        gr.addColorStop(0, 'rgba(' + col + ',' + (0.12 + rnd() * 0.12) + ')');
        gr.addColorStop(1, 'rgba(' + col + ',0)');
        x.fillStyle = gr; x.fillRect(qx - rad, py - rad, rad * 2, rad * 2);
        const gy = y.createRadialGradient(qx, py, 0, qx, py, rad);
        gy.addColorStop(0, 'rgba(' + (light ? '40,40,40' : '170,170,170') + ',0.35)');
        gy.addColorStop(1, 'rgba(128,128,128,0)');
        y.fillStyle = gy; y.fillRect(qx - rad, py - rad, rad * 2, rad * 2);
      });
    }
    // 旋盤のすじ(周方向に一周する細い線)
    for (let i = 0; i < 520; i++) {
      const py = rnd() * H, a = 0.03 + rnd() * 0.08, dark = rnd() < 0.5;
      x.fillStyle = dark ? 'rgba(120,80,30,' + a + ')' : 'rgba(255,240,180,' + a + ')';
      x.fillRect(0, py, W, 0.6 + rnd() * 1.2);
      y.fillStyle = dark ? 'rgba(180,180,180,' + a * 2 + ')' : 'rgba(30,30,30,' + a * 2 + ')';
      y.fillRect(0, py, W, 0.6 + rnd() * 1.2);
    }
    // 上下に走る磨き布のこすり跡(短い斜めの線)
    for (let i = 0; i < 260; i++) {
      const px = rnd() * W, py = rnd() * H, len = 14 + rnd() * 40, ang = (rnd() - 0.5) * 0.5;
      x.strokeStyle = 'rgba(255,238,170,' + (0.04 + rnd() * 0.06) + ')'; x.lineWidth = 0.8;
      x.beginPath(); x.moveTo(px, py); x.lineTo(px + Math.sin(ang) * len, py + Math.cos(ang) * len); x.stroke();
    }
    // くすみ・緑青の点、指のあと
    for (let i = 0; i < 70; i++) {
      const px = rnd() * W, py = rnd() * H, rad = 1.5 + rnd() * 6;
      const green = rnd() < 0.3;
      wrapDraw(W, px, function (qx) {
        const gr = x.createRadialGradient(qx, py, 0, qx, py, rad);
        gr.addColorStop(0, green ? 'rgba(96,120,80,0.35)' : 'rgba(92,60,26,0.38)');
        gr.addColorStop(1, 'rgba(92,60,26,0)');
        x.fillStyle = gr; x.fillRect(qx - rad, py - rad, rad * 2, rad * 2);
        y.fillStyle = 'rgba(210,210,210,0.35)'; y.beginPath(); y.arc(qx, py, rad, 0, 6.283); y.fill();
      });
    }
    for (let i = 0; i < 5; i++) { // 指紋のような楕円の曇り
      const px = rnd() * W, py = rnd() * H, rx = 10 + rnd() * 10, ry = 14 + rnd() * 12;
      wrapDraw(W, px, function (qx) {
        y.fillStyle = 'rgba(230,230,230,0.22)';
        y.beginPath(); y.ellipse(qx, py, rx, ry, rnd() * 3, 0, 6.283); y.fill();
        x.fillStyle = 'rgba(120,84,40,0.10)';
        x.beginPath(); x.ellipse(qx, py, rx, ry, 0, 0, 6.283); x.fill();
      });
    }
    return { map: tex(c), rough: tex(r) };
  }

  const bt = makeBrass(512, 256);
  const brassMat = new THREE.MeshStandardMaterial({
    color: 0xffffff, map: bt.map, roughnessMap: bt.rough, roughness: 1.0, metalness: 0.6, side: THREE.FrontSide
  });
  const bt2 = makeBrass(256, 128);
  const brassSmall = new THREE.MeshStandardMaterial({
    color: 0xffffff, map: bt2.map, roughnessMap: bt2.rough, roughness: 1.0, metalness: 0.6
  });

  // ---- シェード内側の白(縁は白、首元はあたたかく) ----
  function makeInner() {
    const W = 256, H = 256, c = canvas(W, H), x = c.getContext('2d');
    const gr = x.createLinearGradient(0, 0, 0, H); // 上=首元(v=1)、下=縁(v=0)
    gr.addColorStop(0, '#fff2cc'); gr.addColorStop(0.45, '#fbf6e6'); gr.addColorStop(1, '#f6f4ee');
    x.fillStyle = gr; x.fillRect(0, 0, W, H);
    for (let i = 0; i < 300; i++) { // 塗装のわずかなムラ・旋盤のすじ
      x.fillStyle = 'rgba(' + (rnd() < 0.5 ? '200,190,170' : '255,255,255') + ',' + (0.03 + rnd() * 0.05) + ')';
      x.fillRect(0, rnd() * H, W, 0.6 + rnd() * 1.2);
    }
    for (let i = 0; i < 40; i++) {
      const px = rnd() * W, py = rnd() * H, rad = 10 + rnd() * 40;
      wrapDraw(W, px, function (qx) {
        const gg = x.createRadialGradient(qx, py, 0, qx, py, rad);
        gg.addColorStop(0, 'rgba(210,200,175,0.10)'); gg.addColorStop(1, 'rgba(210,200,175,0)');
        x.fillStyle = gg; x.fillRect(qx - rad, py - rad, rad * 2, rad * 2);
      });
    }
    return tex(c);
  }
  const innerMat = new THREE.MeshStandardMaterial({
    color: 0xffffff, map: makeInner(), roughness: 0.6, metalness: 0.0,
    emissive: 0xffe6a8, emissiveIntensity: 0.28, side: THREE.BackSide
  });

  // ---- コード: 黒っぽい布巻き、斜めに撚った目 ----
  function makeCord() {
    const W = 64, H = 128, c = canvas(W, H), x = c.getContext('2d');
    x.fillStyle = '#2b2622'; x.fillRect(0, 0, W, H);
    // 周が W、1 撚りの長さが H: 斜めの縞
    for (let k = -4; k < 12; k++) {
      x.strokeStyle = 'rgba(92,82,70,0.8)'; x.lineWidth = 3;
      x.beginPath(); x.moveTo(0, (k / 8) * H); x.lineTo(W, (k / 8) * H + H * 0.5); x.stroke();
      x.strokeStyle = 'rgba(12,10,8,0.7)'; x.lineWidth = 2;
      x.beginPath(); x.moveTo(0, (k / 8) * H + 8); x.lineTo(W, (k / 8) * H + H * 0.5 + 8); x.stroke();
    }
    for (let i = 0; i < 400; i++) { // 糸の毛羽
      x.fillStyle = 'rgba(' + (rnd() < 0.5 ? '120,108,92' : '10,8,6') + ',' + (0.2 + rnd() * 0.3) + ')';
      x.fillRect(rnd() * W, rnd() * H, 1, 1 + rnd() * 2);
    }
    return tex(c, 1, 14);
  }
  const cordMat = new THREE.MeshStandardMaterial({ color: 0xffffff, map: makeCord(), roughness: 0.92, metalness: 0.0 });

  const darkBrassMat = new THREE.MeshStandardMaterial({ color: 0x6e5428, roughness: 0.55, metalness: 0.55 });
  const bulbMat = new THREE.MeshStandardMaterial({
    color: 0xfff3cc, emissive: 0xffd36a, emissiveIntensity: 0.85, roughness: 0.35, metalness: 0.0,
    transparent: true, opacity: 0.92
  });
  const filMat = new THREE.MeshStandardMaterial({ color: 0xffffff, emissive: 0xffc24a, emissiveIntensity: 1.0, roughness: 0.5 });

  function add(mesh) { mesh.castShadow = true; mesh.receiveShadow = true; g.add(mesh); return mesh; }

  // ---- ドームシェード(外 = 真鍮、内 = 白)。半楕円: 縁 r=15・高さ 17.5 ----
  const R = 15, H = 17.5, T = 0.18, SEG = 64;
  const tTop = Math.acos(2.4 / R); // 首の半径 2.4 で切る
  const outer = [], inner = [];
  for (let i = 0; i <= 40; i++) {
    const t = tTop * i / 40;
    outer.push(new THREE.Vector2(R * Math.cos(t), H * Math.sin(t)));
    inner.push(new THREE.Vector2((R - T) * Math.cos(t), (H - T) * Math.sin(t)));
  }
  add(new THREE.Mesh(new THREE.LatheGeometry(outer, SEG), brassMat));
  add(new THREE.Mesh(new THREE.LatheGeometry(inner, SEG), innerMat));
  // 縁(すこし太い丸みで厚みを見せる)
  const rim = add(new THREE.Mesh(new THREE.TorusGeometry(R - 0.32, 0.32, 10, SEG), brassSmall));
  rim.rotation.x = Math.PI / 2; rim.position.y = 0.32;
  // 縁の近くのプレス線(飾りの細い輪)
  const band = add(new THREE.Mesh(new THREE.TorusGeometry(R * Math.cos(0.30) + 0.05, 0.22, 8, SEG), brassSmall));
  band.rotation.x = Math.PI / 2; band.position.y = H * Math.sin(0.30);

  // ---- 首の金具(カラー)とコードを通すキャップ ----
  const yTop = H * Math.sin(tTop);
  const collar = add(new THREE.Mesh(new THREE.CylinderGeometry(2.9, 3.0, 3.0, 32, 1), brassSmall));
  collar.position.y = yTop - 0.9 + 1.5;
  [yTop - 0.9, yTop + 2.1].forEach(function (yy) {
    const ring = add(new THREE.Mesh(new THREE.TorusGeometry(3.0, 0.3, 8, 32), brassSmall));
    ring.rotation.x = Math.PI / 2; ring.position.y = yy;
  });
  const cap = add(new THREE.Mesh(new THREE.CylinderGeometry(0.95, 2.5, 2.6, 32, 1), brassSmall));
  cap.position.y = yTop + 2.1 + 1.3;
  const yCapTop = yTop + 2.1 + 2.6;

  // ---- 中のソケットと電球 ----
  const socket = add(new THREE.Mesh(new THREE.CylinderGeometry(2.1, 2.1, 4.4, 24, 1), darkBrassMat));
  socket.position.y = yTop - 2.4;
  const bulbNeck = add(new THREE.Mesh(new THREE.CylinderGeometry(1.5, 2.0, 2.0, 20, 1), bulbMat));
  bulbNeck.position.y = yTop - 5.6;
  const bulb = add(new THREE.Mesh(new THREE.SphereGeometry(4.2, 28, 20), bulbMat));
  bulb.scale.set(1, 1.12, 1); bulb.position.y = yTop - 9.6;
  const fil = add(new THREE.Mesh(new THREE.CylinderGeometry(0.12, 0.12, 3.2, 8, 1), filMat));
  fil.position.y = yTop - 9.2;

  // ---- コード ----
  const yCup = 100;
  const cordBot = yCapTop - 0.3, cordTop = yCup - 3.2;
  const cord = add(new THREE.Mesh(new THREE.CylinderGeometry(0.42, 0.42, cordTop - cordBot, 12, 1), cordMat));
  cord.position.y = (cordBot + cordTop) / 2;
  // コードの継ぎ目のしめ具(上のほう)
  const grip = add(new THREE.Mesh(new THREE.CylinderGeometry(0.9, 1.3, 2.2, 20, 1), brassSmall));
  grip.position.y = cordTop - 0.6;

  // ---- 天井の取付けカップ(径 13cm・厚さ 3.2cm。上面 y=100 が天井) ----
  const cupPts = [
    [0.01, yCup - 3.4], [1.2, yCup - 3.4], [3.2, yCup - 3.2], [5.2, yCup - 2.7], [6.0, yCup - 2.0],
    [6.4, yCup - 1.0], [6.5, yCup - 0.2], [6.5, yCup], [0.01, yCup]
  ].map(function (p) { return new THREE.Vector2(p[0], p[1]); });
  add(new THREE.Mesh(new THREE.LatheGeometry(cupPts, 48), brassMat));
  const cupRing = add(new THREE.Mesh(new THREE.TorusGeometry(6.2, 0.28, 8, 48), brassSmall));
  cupRing.rotation.x = Math.PI / 2; cupRing.position.y = yCup - 1.9;
  // カップ下の袋ナット(小さな玉)
  const nut = add(new THREE.Mesh(new THREE.SphereGeometry(1.5, 16, 12), brassSmall));
  nut.scale.set(1, 0.8, 1); nut.position.y = yCup - 3.6;

  return g;
};
