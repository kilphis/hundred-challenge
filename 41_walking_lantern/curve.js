// 脚のしなり。骨のメッシュを、両端(関節)は動かさずに途中だけ曲げる。形は脚ごと(legs.js の femur / tibia)。
// 骨のローカル座標で z = 骨の向き、y = 脚の縦の面の中で骨に直角な向き。
//   上の骨: +y = 上(内)側 / 下の骨: +y = 外側
// 曲線は (0,0) → 点 [u, a] … → (1,0) を通るなめらかな曲線(両端は骨の向きにそろう)。
//   u = 骨の上の位置(0 = 付け根側/膝側)、a = ずれ ÷ 骨の長さ。点1つで弓、+ と − の2つで S 字。
// 中心線のずれ c(z) は userData.curve に残し、bend.js が曲げの計算に使う。
(function () {
  // 区間ごとの3次エルミート。内側の点の傾きは両隣を結ぶ向き、両端の傾きは 0
  function spline(pts) {
    const P = [[0, 0], ...pts.slice().sort((p, q) => p[0] - q[0]), [1, 0]], n = P.length;
    const m = P.map((p, k) => (k === 0 || k === n - 1) ? 0 : (P[k + 1][1] - P[k - 1][1]) / (P[k + 1][0] - P[k - 1][0]));
    return u => {
      u = Math.min(1, Math.max(0, u));
      let k = 0; while (k < n - 2 && u > P[k + 1][0]) k++;
      const h = P[k + 1][0] - P[k][0], t = h > 0 ? (u - P[k][0]) / h : 0, t2 = t * t, t3 = t2 * t;
      return (2 * t3 - 3 * t2 + 1) * P[k][1] + (t3 - 2 * t2 + t) * h * m[k] + (-2 * t3 + 3 * t2) * P[k + 1][1] + (t3 - t2) * h * m[k + 1];
    };
  }

  function makeCurve(L, pts) {
    const s = spline(pts || []);
    const f = z => L * s(z / L);
    const df = z => (f(Math.min(L, z + 0.5)) - f(Math.max(0, z - 0.5))) / (Math.min(L, z + 0.5) - Math.max(0, z - 0.5));
    return { f, df };
  }

  // 曲げる前の形を userData.base に覚えておき、毎回そこから曲げ直す(何度でも手直しできる)
  function bendMesh(o, L, pts) {
    const pos = o.geometry.attributes.position, nor = o.geometry.attributes.normal;
    const b = o.userData.base || (o.userData.base = { pos: pos.array.slice(), nor: nor ? nor.array.slice() : null });
    const c = makeCurve(L, pts), P = pos.array;
    for (let k = 0; k < pos.count; k++) {
      const x = b.pos[k * 3], y = b.pos[k * 3 + 1], z = b.pos[k * 3 + 2];
      P[k * 3] = x; P[k * 3 + 1] = y + c.f(z); P[k * 3 + 2] = z;
      if (nor) {   // ずらし (x, y + c(z), z) に合わせて法線を回す: n' = (nx, ny, nz − c'(z)·ny)
        const nx = b.nor[k * 3], ny = b.nor[k * 3 + 1], nz = b.nor[k * 3 + 2] - c.df(z) * ny, l = Math.hypot(nx, ny, nz) || 1;
        nor.setXYZ(k, nx / l, ny / l, nz / l);
      }
    }
    pos.needsUpdate = true; if (nor) nor.needsUpdate = true;
    o.geometry.computeBoundingSphere(); o.geometry.computeBoundingBox();
    o.userData.curve = c.f;
  }

  // 脚 i の2本の骨を shape.femur / shape.tibia の形に曲げる
  function curveLeg(model, i, shape) {
    const l = model.userData.legs[i];
    bendMesh(l.fm, l.L1, shape.femur); bendMesh(l.tm, l.L2, shape.tibia);
  }

  function curveLegs(model, shapes) {
    const seen = new Set();
    const legs = model.userData.legs;
    for (const l of legs) for (const o of [l.fm, l.tm]) {   // 形を共有している脚(撚り・筋の束)は、曲げる前に脚ごとに複製する
      if (seen.has(o.geometry)) { o.geometry = o.geometry.clone(); o.userData.base = null; }
      seen.add(o.geometry);
    }
    legs.forEach((l, i) => curveLeg(model, i, shapes[i]));
  }

  window.CURVE = { curveLegs, curveLeg, makeCurve, spline };
})();
