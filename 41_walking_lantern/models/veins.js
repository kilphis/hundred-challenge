// 浮き出た脈(脚1本ぶん)。乱数の種から「幹 → 二股に分かれる枝」の通り道を決め、
// 骨の表面(角度 θ × 長さ z)の格子に「脈の高さ h」と「光る芯 g」を書く。形(半径)と模様(テクスチャ)の両方がこの格子を使う。
// 脈の付き方のつまみ(v.*)の意味と範囲は defs.js の veinSliders。
(function () {
  const TAU = 2 * Math.PI;
  function rng(seed) {
    return function () {
      seed |= 0; seed = (seed + 0x6D2B79F5) | 0;
      let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };

  // 通り道: 幹ごとに二分木。分かれきった枝の先1本 = 1本の通り道(分かれる前は兄弟と重なっている)
  // Lt = 脚全体の長さ(上の骨 + 下の骨)。z は付け根から(fromFoot なら足先から)測る
  function layout(v, Lt) {
    const R = rng(v.seed), ch = [];
    for (let m = 0; m < v.trunks; m++) {
      const t = { base: TAU * m / v.trunks + 0.2 + (R() - 0.5) * 0.25, ph: [R() * TAU, R() * TAU, R() * TAU], glowAll: m % 3 === 0 };
      const grow = (path, lvl, z) => {
        const can = lvl < v.depth && (lvl === 0 || R() < v.split);
        const zs = lvl === 0 ? Lt * v.start * (0.35 + 1.3 * R()) : z + Lt * v.gap * (0.45 + 1.1 * R());
        if (!can || zs > Lt) { ch.push({ t, path }); return; }
        grow(path.concat([[zs, -1, lvl]]), lvl + 1, zs);
        grow(path.concat([[zs, +1, lvl]]), lvl + 1, zs);
      };
      grow([], 0, 0);
    }
    return { v, Lt, ch, blend: 0.12 * Lt };
  }

  // 長さ zg(付け根から測った脚全体の位置)での、通り道ごとの 中心角 C・幅 Wd・高さ Wt・光 Gf
  function row(Y, zg, C, Wd, Wt, Gf) {
    const v = Y.v, z = v.fromFoot ? Y.Lt - zg : zg, tw = v.twist * TAU / Y.Lt;
    Y.ch.forEach((c, k) => {
      const T = c.t;
      let cen = T.base + tw * z + v.wave * (0.32 * Math.sin(z * 0.011 + T.ph[0]) + 0.18 * Math.sin(z * 0.029 + T.ph[1]));
      let sw = 0, s0 = 0, wt = 1;
      for (const [zs, sg, l] of c.path) {
        const s = smooth(zs, zs + Y.blend, z);
        cen += sg * v.spread * Math.pow(0.73, l) * s; sw += s * Math.pow(0.44, l); wt -= 0.06 * s;
        if (l === 0) s0 = s;
      }
      C[k] = cen; Wd[k] = 0.15 * v.width * Math.max(0.15, 1 - v.shrink * sw); Wt[k] = wt;
      const glowOn = T.glowAll || (c.path.length > 0 && c.path[0][1] > 0);
      Gf[k] = glowOn ? wt * (0.35 + 0.65 * s0) * (0.55 + 0.45 * Math.sin(z * 0.04 + T.ph[2])) : 0;
    });
  }

  // 骨1本の格子。行 py = 0 が骨の先(z = L)。CanvasTexture の上下(flipY)に合わせてある
  function grid(Y, W, H, L, zOff) {
    const n = Y.ch.length, h = new Float32Array(W * H), g = new Float32Array(W * H);
    const C = new Float32Array(n), Wd = new Float32Array(n), Wt = new Float32Array(n), Gf = new Float32Array(n);
    for (let py = 0; py < H; py++) {
      row(Y, zOff + (1 - (py + 0.5) / H) * L, C, Wd, Wt, Gf);
      for (let px = 0; px < W; px++) {
        const th = (px + 0.5) / W * TAU; let hh = 0, gg = 0;
        for (let k = 0; k < n; k++) {
          let d = th - C[k]; d -= TAU * Math.round(d / TAU);
          const q = d / Wd[k]; if (q * q > 9) continue;
          const e = Math.exp(-q * q) * Wt[k]; if (e > hh) hh = e;
          if (Gf[k] > 0) { const r = q / 0.3, gl = Math.exp(-r * r) * Gf[k]; if (gl > gg) gg = gl; }
        }
        h[py * W + px] = hh; g[py * W + px] = gg;
      }
    }
    return { W, H, L, h, g };
  }

  // 格子から (θ, z) の脈の高さを読む(横は一周で折り返し、縦は端で止める)
  function sample(G, th, z) {
    const W = G.W, H = G.H;
    const x = (th / TAU) * W - 0.5, y = Math.min(H - 1, Math.max(0, (1 - z / G.L) * H - 0.5));
    const xf = Math.floor(x), fx = x - xf, x0 = ((xf % W) + W) % W, x1 = (x0 + 1) % W;
    const y0 = Math.floor(y), y1 = Math.min(H - 1, y0 + 1), fy = y - y0, h = G.h;
    const a = h[y0 * W + x0] * (1 - fx) + h[y0 * W + x1] * fx, b = h[y1 * W + x0] * (1 - fx) + h[y1 * W + x1] * fx;
    return a * (1 - fy) + b * fy;
  }
  // 半径 = 骨の太さ × (谷 〜 脈の頂)。height = 盛り上がり(1 で元の 0.86〜1.03)
  const radFn = (rFn, G, height) => (th, z) => rFn(z) * (1 - 0.14 * height + 0.17 * height * sample(G, th, z));

  // 模様(錆びた鉄 + 脈の明るさ)と、光る芯の emissive マップ
  function paint(G, height, seed) {
    const R = rng(seed), W = G.W, H = G.H;
    const mk = () => { const c = document.createElement('canvas'); c.width = W; c.height = H; const x = c.getContext('2d'); return [c, x, x.createImageData(W, H)]; };
    const [c1, x1, i1] = mk(), [c2, x2, i2] = mk();
    for (let py = 0; py < H; py++) {
      const v = 1 - (py + 0.5) / H;
      for (let px = 0; px < W; px++) {
        const u = (px + 0.5) / W, k = py * W + px, o = k * 4, f = G.h[k] * height, g = G.g[k];
        const mot = 0.5 + 0.25 * Math.sin(u * 37 + v * 11) + 0.25 * Math.sin(u * 13 - v * 29 + 1.3), n = (R() - 0.5) * 12;
        const rust = Math.max(0, Math.sin(u * 17 + v * 9) * Math.sin(u * 5 - v * 23) - 0.5) * 60;
        i1.data[o] = 30 + mot * 16 + f * 46 + rust + n; i1.data[o + 1] = 27 + mot * 13 + f * 38 + rust * 0.45 + n; i1.data[o + 2] = 24 + mot * 11 + f * 32 + rust * 0.2 + n; i1.data[o + 3] = 255;
        i2.data[o] = 255 * g; i2.data[o + 1] = 125 * g; i2.data[o + 2] = 30 * g * g; i2.data[o + 3] = 255;
      }
    }
    x1.putImageData(i1, 0, 0); x2.putImageData(i2, 0, 0);
    return [new THREE.CanvasTexture(c1), new THREE.CanvasTexture(c2)];
  }

  window.VEIN41 = { layout, grid, radFn, paint };
})();
