import * as THREE from 'three';
import { PAINT } from './defs';

// PLATEAU の質感(PNG)は読まない。かわりに建物(_batchid)ごとに壁の色を決め、屋根は暗い色にして
// 頂点色として焼く。1つの建物は、どの LOD でも同じ色になるよう、重心の位置から色を決める。

// 質感を読まない GLTF 拡張: 材質から色の画像を外す(画像は読まれず、GPU に載らない)
export const noTexturePlugin = (parser: any) => ({
  name: 'NO_TEXTURE',
  beforeRoot() {
    for (const m of parser.json.materials ?? []) {
      if (m.pbrMetallicRoughness) delete m.pbrMetallicRoughness.baseColorTexture;
      delete m.normalTexture; delete m.occlusionTexture; delete m.emissiveTexture;
    }
    return null;
  },
});

const material = new THREE.MeshLambertMaterial({ vertexColors: true });
const wall = PAINT.walls.map((c) => new THREE.Color(c));
const roof = PAINT.roofs.map((c) => new THREE.Color(c));
const hash = (n: number) => { n = Math.imul(n ^ (n >>> 15), 2246822507); n = Math.imul(n ^ (n >>> 13), 3266489909); return ((n ^ (n >>> 16)) >>> 0) / 4294967296; };
const smooth = (a: number, b: number, x: number) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };

type Batch = { sx: number; sy: number; sz: number; n: number; minY: number; seed: number };

/** 読み込んだタイルの全メッシュを、頂点色つきの1つの材質に差し替える */
export function paintTile(scene: THREE.Object3D) {
  const meshes: THREE.Mesh[] = [];
  scene.traverse((o) => { if ((o as THREE.Mesh).isMesh) meshes.push(o as THREE.Mesh); });
  const origin = scene.position; // CESIUM_RTC の中心。LOD が違っても同じ建物が同じ値になる
  const batches = new Map<number, Batch>();
  const batchOf = (m: THREE.Mesh) => m.geometry.getAttribute('_batchid') as THREE.BufferAttribute | undefined;

  for (const m of meshes) { // 1周目: 建物ごとの重心と最も低い点
    const pos = m.geometry.getAttribute('position'), id = batchOf(m);
    for (let i = 0; i < pos.count; i++) {
      const k = id ? id.getX(i) : -1;
      let b = batches.get(k); if (!b) batches.set(k, (b = { sx: 0, sy: 0, sz: 0, n: 0, minY: Infinity, seed: 0 }));
      b.sx += pos.getX(i); b.sy += pos.getY(i); b.sz += pos.getZ(i); b.n++; b.minY = Math.min(b.minY, pos.getY(i));
    }
  }
  for (const b of batches.values()) { // 重心(RTC込み)を 6 m の格子に丸めて種にする
    const q = (v: number) => Math.round(v / PAINT.cell);
    b.seed = Math.imul(q(b.sx / b.n + origin.x), 73856093) ^ Math.imul(q(b.sz / b.n + origin.z), 19349663) ^ Math.imul(q(b.sy / b.n + origin.y), 83492791);
  }
  const c = new THREE.Color();
  for (const m of meshes) { // 2周目: 頂点色
    const pos = m.geometry.getAttribute('position'), nor = m.geometry.getAttribute('normal'), id = batchOf(m);
    const col = new Float32Array(pos.count * 3);
    for (let i = 0; i < pos.count; i++) {
      const b = batches.get(id ? id.getX(i) : -1)!;
      const r = hash(b.seed);
      const isRoof = nor.getY(i) > PAINT.roofNormalY;
      if (isRoof) c.copy(roof[Math.floor(hash(b.seed + 7) * roof.length)]);
      else c.copy(wall[Math.floor(r * wall.length)]).multiplyScalar(0.94 + 0.12 * hash(b.seed + 3));
      // 低いところほど暗く(足元のかげ)。屋根は一定
      if (!isRoof) c.multiplyScalar(PAINT.foot + (1 - PAINT.foot) * smooth(0, PAINT.footH, pos.getY(i) - b.minY));
      col[i * 3] = c.r; col[i * 3 + 1] = c.g; col[i * 3 + 2] = c.b;
    }
    m.geometry.setAttribute('color', new THREE.BufferAttribute(col, 3));
    m.material = material;
  }
}
