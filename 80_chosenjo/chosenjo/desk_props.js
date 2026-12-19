/* 机の3D版の部品: 木目・窓の格子の光・小道具(ランプ・封筒・マグ)。three を受け取って作る */
export function woodTexture(THREE, w) {
  const c = document.createElement('canvas'); c.width = c.height = 1024;
  const g = c.getContext('2d'); g.fillStyle = w.base; g.fillRect(0, 0, 1024, 1024);
  let s = 12345; const R = () => (s = (s * 16807) % 2147483647) / 2147483647;
  for (let i = 0; i < 700; i++) {
    g.strokeStyle = w.grain; g.globalAlpha = .04 + R() * .13; g.lineWidth = .6 + R() * 2.2;
    const y = R() * 1024, a = (R() - .5) * 14; g.beginPath(); g.moveTo(0, y);
    g.bezierCurveTo(300, y + a, 700, y - a, 1024, y + (R() - .5) * 8); g.stroke();
  }
  g.globalAlpha = .5; g.strokeStyle = w.joint; g.lineWidth = 3;
  for (const y of [256, 512, 768]) { g.beginPath(); g.moveTo(0, y); g.lineTo(1024, y); g.stroke(); }
  g.globalAlpha = 1;
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(2.4, 1.6); t.anisotropy = 8;
  return t;
}

export function windowGobo(THREE) {
  const c = document.createElement('canvas'); c.width = c.height = 512; const g = c.getContext('2d');
  g.fillStyle = '#000'; g.fillRect(0, 0, 512, 512); g.filter = 'blur(5px)'; g.fillStyle = '#fff';
  const pad = 70, gap = 14, n = 2, cell = (512 - pad * 2 - gap * (n - 1)) / n;
  for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) g.fillRect(pad + i * (cell + gap), pad + j * (cell + gap), cell, cell);
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; return t;
}

/* 部屋: 奥の壁・窓(夜空と月)・窓枠・窓台・巾木。r は desk_defs の room */
export function makeRoom(THREE, r) {
  const g = new THREE.Group(), z = r.wallZ, w = r.win;
  const wall = new THREE.Mesh(new THREE.PlaneGeometry(24, 9), std(THREE, { color: r.wall, roughness: 1 })); wall.position.set(0, 4.5, z); wall.receiveShadow = true; g.add(wall);
  const c = document.createElement('canvas'); c.width = 256; c.height = 160; const x = c.getContext('2d');
  const gr = x.createLinearGradient(0, 0, 0, 160); gr.addColorStop(0, '#16213f'); gr.addColorStop(1, '#3b4f80'); x.fillStyle = gr; x.fillRect(0, 0, 256, 160);
  let s = 7; const R = () => (s = (s * 16807) % 2147483647) / 2147483647;
  for (let i = 0; i < 40; i++) { x.fillStyle = `rgba(255,255,255,${.3 + R() * .5})`; x.fillRect(R() * 256, R() * 110, 1.2, 1.2); }
  x.fillStyle = '#eef2ff'; x.beginPath(); x.arc(70, 44, 14, 0, 7); x.fill(); x.fillStyle = '#2a3a66'; x.beginPath(); x.arc(77, 40, 12, 0, 7); x.fill();
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace;
  const glass = new THREE.Mesh(new THREE.PlaneGeometry(w.w, w.h), new THREE.MeshBasicMaterial({ map: t, fog: false })); glass.position.set(w.x, w.y, z + .01); g.add(glass);
  const fm = std(THREE, { color: '#0e121c', roughness: .8 }), box = (bw, bh, bd, px, py, pz) => { const m = new THREE.Mesh(new THREE.BoxGeometry(bw, bh, bd), fm); m.position.set(px, py, pz); g.add(m); };
  const T = .07;
  box(w.w + 2 * T, T, .1, w.x, w.y + w.h / 2 + T / 2, z + .04); box(w.w + 2 * T, T, .1, w.x, w.y - w.h / 2 - T / 2, z + .04);
  box(T, w.h, .1, w.x - w.w / 2 - T / 2, w.y, z + .04); box(T, w.h, .1, w.x + w.w / 2 + T / 2, w.y, z + .04);
  box(.045, w.h, .06, w.x, w.y, z + .04); box(w.w, .045, .06, w.x, w.y, z + .04);
  box(w.w + .4, .06, .3, w.x, w.y - w.h / 2 - .1, z + .15);   // 窓台
  box(24, .32, .06, 0, .16, z + .03);                          // 巾木
  return g;
}

const std = (THREE, o) => new THREE.MeshStandardMaterial(o);
const add = (grp, m) => { m.castShadow = m.receiveShadow = true; grp.add(m); return m; };

const PROPS = {
  mug(THREE) {
    const g = new THREE.Group(), m = std(THREE, { color: '#e9e4d8', roughness: .5 });
    add(g, new THREE.Mesh(new THREE.CylinderGeometry(.2, .18, .34, 28), m)).position.y = .17;
    const h = add(g, new THREE.Mesh(new THREE.TorusGeometry(.1, .028, 10, 20, Math.PI), m)); h.position.set(.2, .18, 0); h.rotation.z = -Math.PI / 2;
    const tea = new THREE.Mesh(new THREE.CircleGeometry(.17, 24), std(THREE, { color: '#5a3318', roughness: .3 })); tea.rotation.x = -Math.PI / 2; tea.position.y = .3; g.add(tea);
    g.position.set(1.85, 0, -.6); return g;
  },
  lamp(THREE) {
    const g = new THREE.Group(), metal = std(THREE, { color: '#2f3b36', roughness: .45, metalness: .5 });
    add(g, new THREE.Mesh(new THREE.CylinderGeometry(.32, .38, .08, 28), metal)).position.y = .04;
    const arm = add(g, new THREE.Mesh(new THREE.CylinderGeometry(.03, .03, 1.5, 10), metal)); arm.position.set(0, .8, 0); arm.rotation.z = -.12;
    const shade = add(g, new THREE.Mesh(new THREE.CylinderGeometry(.18, .46, .42, 32, 1, true), std(THREE, { color: '#2f4a3c', roughness: .4, metalness: .3, side: THREE.DoubleSide })));
    shade.position.set(-.08, 1.62, 0); shade.rotation.z = .12;
    const bulb = new THREE.Mesh(new THREE.SphereGeometry(.11, 16, 12), new THREE.MeshBasicMaterial({ color: '#ffe2ae' })); bulb.position.set(-.08, 1.5, 0); bulb.name = 'bulb'; g.add(bulb);
    g.position.set(-1.45, 0, -.15); g.rotation.y = 0; return g;
  },
  books(THREE) {
    const g = new THREE.Group(); let y = 0;
    for (const [w, h, d, col, yaw] of [[1.0, .16, .72, '#5a2f2a', 0], [.9, .12, .66, '#2d4a5e', .12], [.82, .14, .6, '#6a5a2c', -.08]]) {
      const b = add(g, new THREE.Mesh(new THREE.BoxGeometry(w, h, d), std(THREE, { color: col, roughness: .8 }))); b.position.y = y + h / 2; b.rotation.y = yaw; y += h;
    }
    g.position.set(-.3, 0, -1.7); g.rotation.y = .2; return g;
  },
  pen(THREE) {
    const g = new THREE.Group(), m = add(g, new THREE.Mesh(new THREE.CylinderGeometry(.03, .03, .9, 10), std(THREE, { color: '#1a1f2e', roughness: .4, metalness: .4 })));
    m.rotation.z = Math.PI / 2; m.position.y = .03; g.position.set(-1.7, 0, 1.0); g.rotation.y = .35; return g;
  },
  envelope(THREE) {
    const g = new THREE.Group(), cream = std(THREE, { color: '#efe5cf', roughness: .9 }), inner = std(THREE, { color: '#b9a98c', roughness: .95 });
    add(g, new THREE.Mesh(new THREE.BoxGeometry(2.3, .03, 1.45), cream)).position.y = .015;
    const fl = new THREE.Shape(); fl.moveTo(-1.15, 0); fl.lineTo(1.15, 0); fl.lineTo(0, 1.0); fl.closePath();
    const flap = add(g, new THREE.Mesh(new THREE.ShapeGeometry(fl), new THREE.MeshStandardMaterial({ color: '#e6dac0', roughness: .9, side: THREE.DoubleSide })));
    flap.rotation.x = -Math.PI / 2 + .14; flap.position.set(0, .035, -.72);
    const slot = new THREE.Mesh(new THREE.PlaneGeometry(2.1, .5), inner); slot.rotation.x = -Math.PI / 2; slot.position.set(0, .032, -.45); g.add(slot);
    g.position.set(1.0, 0, -.95); g.rotation.y = -.22; return g;
  },
};
export const makeProps = (THREE, names) => names.map(n => PROPS[n](THREE));
