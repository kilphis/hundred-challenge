import * as THREE from 'three';
import { BIRD, FLIGHT } from './defs';

// スズメのローポリ。体長 1 の単位で組み、最後に BIRD.size を掛ける。前は -Z、上は +Y、右は +X。
// 三面図(../assets/sparrow_3d_turnaround_*)の、頭の栗色・頬の白・黒い喉と耳斑・背の縞・翼の白い帯・扇形の尾を写した。
const COL = {
  crown: '#8a4524', back: '#a8744a', streak: '#7d5434', belly: '#e2d6bf', cheek: '#f1ece0', bib: '#2a2420',
  beak: '#4a4a4c', tail: '#7a5a3c', tail2: '#69492f', wing: '#93704c', wing2: '#7a5a3a', bar: '#efe6d0', leg: '#d9a89c',
};

/** 三角形ごとに色を付けた、面がはっきり見えるメッシュにする */
function faceted(geo: THREE.BufferGeometry, color: (c: THREE.Vector3, i: number) => string, rough = 0.85) {
  const g = geo.index ? geo.toNonIndexed() : geo;
  const pos = g.attributes.position;
  const colors = new Float32Array(pos.count * 3);
  const a = new THREE.Vector3(), b = new THREE.Vector3(), c = new THREE.Vector3(), cen = new THREE.Vector3(), col = new THREE.Color();
  for (let f = 0; f < pos.count / 3; f++) {
    a.fromBufferAttribute(pos, f * 3); b.fromBufferAttribute(pos, f * 3 + 1); c.fromBufferAttribute(pos, f * 3 + 2);
    cen.copy(a).add(b).add(c).multiplyScalar(1 / 3);
    col.set(color(cen, f));
    for (let k = 0; k < 3; k++) colors.set([col.r, col.g, col.b], (f * 3 + k) * 3);
  }
  g.setAttribute('color', new THREE.BufferAttribute(colors, 3));
  g.computeVertexNormals();
  return new THREE.Mesh(g, new THREE.MeshStandardMaterial({ vertexColors: true, flatShading: true, roughness: rough, metalness: 0, side: THREE.DoubleSide }));
}

/** +Z へ伸びる、先がすぼまる羽(XZ 平面) */
function featherGeo(len: number, w: number) {
  const g = new THREE.BufferGeometry();
  const t = w * 0.28;
  g.setAttribute('position', new THREE.Float32BufferAttribute([-w / 2, 0, 0, w / 2, 0, 0, t, 0, len, -t, 0, len], 3));
  g.setIndex([0, 1, 2, 0, 2, 3]);
  return g;
}
const solid = (geo: THREE.BufferGeometry, color: string, rough = 0.85) =>
  new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ color, flatShading: true, roughness: rough, side: THREE.DoubleSide }));

export type Pose = {
  flap: number;   // 翼の上下角(rad)。+で上げ
  sweep: number;  // 翼を後ろへ引く角
  fold: number;   // 0=広げる 1=畳む(外側の翼を折り、羽の扇を閉じる)
  tail: number;   // 尾の開き 0〜1
};
const UP_REF = FLIGHT.wingUp;

const FEATHER_LEN = [0.50, 0.56, 0.55, 0.52, 0.48, 0.43, 0.38];

function buildWing() {
  const wing = new THREE.Group();
  // 腕(内側の翼): 台形 + 白い帯 + 後縁の羽
  const arm = new THREE.BufferGeometry();
  arm.setAttribute('position', new THREE.Float32BufferAttribute([0, 0, -0.12, 0.42, 0, -0.06, 0.42, 0, 0.22, 0, 0, 0.28], 3));
  arm.setIndex([0, 1, 2, 0, 2, 3]);
  wing.add(faceted(arm, () => COL.wing));
  const bar = new THREE.BufferGeometry();
  bar.setAttribute('position', new THREE.Float32BufferAttribute([0.1, 0.004, -0.02, 0.4, 0.004, 0.0, 0.4, 0.004, 0.06, 0.1, 0.004, 0.05], 3));
  bar.setIndex([0, 1, 2, 0, 2, 3]);
  wing.add(solid(bar, COL.bar));
  for (let i = 0; i < 4; i++) {
    const f = solid(featherGeo(0.24, 0.11), i % 2 ? COL.wing2 : COL.wing);
    f.position.set(0.05 + i * 0.1, -0.002, 0.24 + i * 0.0);
    wing.add(f);
  }
  // 手(外側の翼): 肘で折れ、初列風切羽が扇に開く
  const hand = new THREE.Group();
  hand.position.set(0.42, 0, 0);
  const feathers: THREE.Group[] = [];
  FEATHER_LEN.forEach((len, i) => {
    const holder = new THREE.Group();
    const m = solid(featherGeo(len, 0.115), i % 2 ? COL.wing2 : COL.wing);
    m.rotation.y = Math.PI / 2; // +X へ伸ばす
    holder.add(m);
    hand.add(holder);
    feathers.push(holder);
  });
  wing.add(hand);
  return { wing, hand, feathers };
}

export function createBird() {
  const root = new THREE.Group();      // 位置と向き(flight から)
  const body = new THREE.Group();      // 見た目の傾き
  root.add(body);

  const torso = faceted(new THREE.IcosahedronGeometry(1, 1).scale(0.36, 0.38, 0.62), (c, i) => {
    if (c.y > 0.1) return c.y > 0.17 && Math.abs(c.x) < 0.2 && i % 3 === 0 ? COL.streak : COL.back;
    return COL.belly;
  });
  torso.position.set(0, 0, 0.05);
  body.add(torso);

  const head = faceted(new THREE.IcosahedronGeometry(0.22, 1).scale(1, 0.95, 1.05), (c) => {
    if (c.y > 0.07) return COL.crown;
    if (c.z < -0.05 && c.y < 0.01 && Math.abs(c.x) < 0.1) return COL.bib;
    if (Math.abs(c.x) > 0.1 && c.y > -0.06 && c.z > -0.12) return COL.bib;
    return COL.cheek;
  });
  head.position.set(0, 0.17, -0.42);
  body.add(head);
  const beak = solid(new THREE.ConeGeometry(0.06, 0.17, 4).rotateX(-Math.PI / 2), COL.beak);
  beak.position.set(0, 0.13, -0.66);
  body.add(beak);
  for (const s of [-1, 1]) {
    const eye = solid(new THREE.SphereGeometry(0.03, 6, 4), '#111');
    eye.position.set(0.115 * s, 0.2, -0.55);
    body.add(eye);
    const leg = solid(new THREE.CylinderGeometry(0.02, 0.015, 0.22, 4).rotateX(Math.PI / 2), COL.leg);
    leg.position.set(0.09 * s, -0.3, 0.22);
    body.add(leg);
  }

  // 尾: 5枚の羽の扇
  const tail = new THREE.Group();
  tail.position.set(0, 0.0, 0.42);
  tail.rotation.x = 0.1;
  const tailF: THREE.Group[] = [];
  for (let i = 0; i < 5; i++) {
    const h = new THREE.Group();
    h.add(solid(featherGeo(0.62 - Math.abs(i - 2) * 0.03, 0.15), i % 2 ? COL.tail2 : COL.tail));
    tail.add(h); tailF.push(h);
  }
  body.add(tail);

  // 翼(左右。左は x を反転して同じ形を使う)
  const R = buildWing(), L = buildWing();
  R.wing.position.set(0.2, 0.14, -0.08);
  L.wing.position.set(-0.2, 0.14, -0.08);
  L.wing.scale.x = -1;
  body.add(R.wing, L.wing);

  root.scale.setScalar(BIRD.size);
  root.traverse((o) => { if ((o as THREE.Mesh).isMesh) (o as THREE.Mesh).frustumCulled = false; });

  function setPose(p: Pose) {
    const spread = 1 - 0.78 * p.fold;
    for (const [w, sgn] of [[R, 1], [L, -1]] as const) {
      w.wing.rotation.z = p.flap * sgn;
      // 後ろから見ても翼の面が見えるように、前縁を上げて面を後ろへ向ける(上げているほど強く)
      w.wing.rotation.x = (0.3 + 0.5 * Math.max(0, p.flap / UP_REF)) * (1 - p.fold) + 0.1;
      w.wing.rotation.y = -p.sweep * sgn;
      w.hand.rotation.z = p.flap * 0.38 - p.fold * 0.55;
      w.hand.rotation.y = -p.fold * 1.15;
      w.feathers.forEach((f, i) => { f.rotation.y = -(-0.2 + (i / 6) * 1.0) * spread; });
    }
    tailF.forEach((h, i) => { h.rotation.y = (i - 2) * (0.07 + 0.2 * p.tail); });
  }
  setPose({ flap: 0.3, sweep: 0.1, fold: 0, tail: 0.5 });
  return { root, body, setPose };
}
