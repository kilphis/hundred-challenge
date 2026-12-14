// dotp_engine.js — 「パーツを関数で定義して、ドットに落とす」エンジン(day44 sprite.js と同じ考え方)。
// 形 = (x,y)=>真偽 の関数。fill で塗る → 明暗3段+線の色は基本色1つから自動で作る → finish で輪郭を付ける。
// 座標は連続座標(ピクセル (px,py) の中心は px+0.5)。中心線は x=32(幅64のとき)。
const DP = (() => {
  const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
  const frac = v => v - Math.floor(v);
  const hash = (x, y) => frac(Math.sin(x * 12.9898 + y * 78.233) * 43758.5453);

  // ---- 色: HSL で明暗を作る。明るい側は黄へ、暗い側は青紫へ色相をずらす ----
  const hex2rgb = h => [(h >> 16) & 255, (h >> 8) & 255, h & 255];
  function rgb2hsl([r, g, b]) {
    r /= 255; g /= 255; b /= 255;
    const mx = Math.max(r, g, b), mn = Math.min(r, g, b), l = (mx + mn) / 2, d = mx - mn;
    if (!d) return [0, 0, l];
    const s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn);
    const h = mx === r ? (g - b) / d + (g < b ? 6 : 0) : mx === g ? (b - r) / d + 2 : (r - g) / d + 4;
    return [h * 60, s, l];
  }
  function hsl2rgb([h, s, l]) {
    h = (((h % 360) + 360) % 360) / 360;
    const q = l < 0.5 ? l * (1 + s) : l + s - l * s, p = 2 * l - q;
    const f = t => { t = (t + 1) % 1; return t < 1 / 6 ? p + (q - p) * 6 * t : t < 1 / 2 ? q : t < 2 / 3 ? p + (q - p) * (2 / 3 - t) * 6 : p; };
    return [f(h + 1 / 3), f(h), f(h - 1 / 3)].map(v => Math.round(clamp(v, 0, 1) * 255));
  }
  // 色相を目標へ少しだけ寄せる(最大 lim 度。肌やベージュが赤く転ばないように)
  const toward = (h, t, k, lim = 99) => h + clamp((((t - h + 540) % 360) - 180) * k, -lim, lim);
  // ramp: [明, 基, 影, 線]。添字 0..3 がそのまま「トーン」になる
  function ramp(hex) {
    const [h, s, l] = rgb2hsl(hex2rgb(hex));
    const k = l > 0.6 ? 0.78 : 0.95;               // 明るい色ほど、影で彩度を落とす
    return [
      hsl2rgb([toward(h, 55, 0.08, 8), s * 0.95, clamp(l + 0.09, 0, 0.97)]),
      hex2rgb(hex),
      hsl2rgb([toward(h, 258, 0.14, 10), clamp(s * k, 0, 1), clamp(l - 0.13, 0.05, 1)]),
      hsl2rgb([toward(h, 250, 0.22, 14), clamp(s * k * 0.9, 0, 1), l * (l > 0.7 ? 0.66 : 0.5)]),
    ];
  }
  const mix = (a, b, k) => a.map((v, i) => Math.round(v + (b[i] - v) * k));

  // ---- 形 ----
  const ellipse = (cx, cy, rx, ry) => (x, y) => ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1;
  const capsule = (a, b, r0, r1 = r0) => (x, y) => {
    const dx = b[0] - a[0], dy = b[1] - a[1], L = dx * dx + dy * dy;
    const t = L ? clamp(((x - a[0]) * dx + (y - a[1]) * dy) / L, 0, 1) : 0;
    const r = r0 + (r1 - r0) * t;
    return (x - a[0] - dx * t) ** 2 + (y - a[1] - dy * t) ** 2 <= r * r;
  };
  const poly = pts => (x, y) => {
    let c = false;
    for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
      const [xi, yi] = pts[i], [xj, yj] = pts[j];
      if ((yi > y) !== (yj > y) && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) c = !c;
    }
    return c;
  };
  const rect = (x0, y0, x1, y1) => (x, y) => x >= x0 && x < x1 && y >= y0 && y < y1;
  const or = (...f) => (x, y) => f.some(g => g(x, y));
  const and = (...f) => (x, y) => f.every(g => g(x, y));
  const minus = (a, b) => (x, y) => a(x, y) && !b(x, y);
  const mirror = (f, cx = 32) => (x, y) => f(2 * cx - x, y);
  const mirrorPts = (pts, cx = 32) => pts.map(([x, y]) => [2 * cx - x, y]);
  // ふわふわの縁(フリース・髪の端): 座標をドット単位のノイズでずらす
  const fuzzy = (f, amp) => (x, y) => f(
    x + (hash(Math.floor(x), Math.floor(y)) - 0.5) * 2 * amp,
    y + (hash(Math.floor(y) + 7, Math.floor(x) + 3) - 0.5) * 2 * amp);

  // ---- スプライト ----
  const sprite = (W, H) => ({ W, H, id: new Int16Array(W * H).fill(-1), rgb: new Uint8Array(W * H * 3), parts: [], tf: { ox: 0, oy: 0, k: 0, y0: 0 } });
  // 部品群の変換: 平行移動(ox,oy)+ y0 を支点にした傾き k(上ほど右へ k ドット/ドット)。以降の fill/stroke/stamp が「ローカル座標」で書ける
  const setTf = (s, o) => { s.tf = { ox: 0, oy: 0, k: 0, y0: 0, ...o }; };
  const loc = (t, x, y) => { const ly = y - t.oy; return [x - t.ox - t.k * (t.y0 - ly), ly]; };
  const scr = (t, [x, y]) => [x + t.ox + t.k * (t.y0 - y), y + t.oy];
  const put = (s, i, c, id) => { s.rgb[i * 3] = c[0]; s.rgb[i * 3 + 1] = c[1]; s.rgb[i * 3 + 2] = c[2]; s.id[i] = id; };

  // 塗る。o: ol(輪郭する) flat(陰影なし) th(明/影のしきい値) light(光の向き) dither(影の境を市松に) tex(px,py,tone)=>トーン番号|rgb|null
  function fill(s, shape, mat, o = {}) {
    const { W, H } = s, id = s.parts.length;
    s.parts.push({ mat, ol: o.ol !== false });
    const cov = [], T = s.tf; let x0 = W, x1 = -1, y0 = H, y1 = -1;
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) if (shape(...loc(T, x + 0.5, y + 0.5))) {
      cov.push(y * W + x);
      if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y;
    }
    if (!cov.length) return id;
    const cx = (x0 + x1 + 1) / 2, cy = (y0 + y1 + 1) / 2, hw = (x1 - x0 + 1) / 2, hh = (y1 - y0 + 1) / 2;
    const [lx, ly] = o.light || [-0.55, -0.8], [thi, tlo] = o.th || [0.55, -0.25];
    for (const i of cov) {
      const px = i % W, py = (i / W) | 0;
      let t = 1;
      if (!o.flat) {
        const sh = ((px + 0.5 - cx) / hw) * lx + ((py + 0.5 - cy) / hh) * ly;
        t = sh > thi ? 0 : sh < tlo ? 2 : 1;
        if (o.dither && t === 1 && sh < tlo + 0.18 && (px + py) % 2 === 0) t = 2;
      }
      let c = mat[t];
      if (o.tex) { const r = o.tex(px - T.ox, py - T.oy, t); if (r != null) c = typeof r === 'number' ? mat[r] : r; }
      put(s, i, c, id);
    }
    return id;
  }

  // 折り目・ハイライトの線。その部品のドットの上にだけ描く(はみ出さない)
  function stroke(s, id, pts, tone, r = 0.62) {
    const segs = [], q = pts.map(p => scr(s.tf, p)); for (let k = 0; k + 1 < q.length; k++) segs.push(capsule(q[k], q[k + 1], r));
    const c0 = typeof tone === 'number' ? s.parts[id].mat[tone] : tone;
    for (let y = 0; y < s.H; y++) for (let x = 0; x < s.W; x++) {
      const i = y * s.W + x;
      if (s.id[i] === id && segs.some(f => f(x + 0.5, y + 0.5))) put(s, i, c0, id);
    }
  }

  // 小さな絵(目・口)をそのまま置く。rows の文字 → leg の色。flip で左右反転
  function stamp(s, x0, y0, rows, leg, flip = false) {
    const id = s.parts.length; s.parts.push({ mat: null, ol: false });
    const cy = y0 + rows.length / 2, [sx, sy] = scr(s.tf, [x0, cy]);
    x0 += Math.round(sx - x0); y0 += Math.round(sy - cy);
    rows.forEach((row, dy) => {
      for (let dx = 0; dx < row.length; dx++) {
        const ch = row[flip ? row.length - 1 - dx : dx], c = leg[ch];
        const X = x0 + dx, Y = y0 + dy;
        if (c && X >= 0 && X < s.W && Y >= 0 && Y < s.H) put(s, Y * s.W + X, c, id);
      }
    });
    return id;
  }

  // 輪郭: 上に重なった部品の縁に、その色の「線」トーンを1ドット。外側(透明)は濃く、部品どうしは影色との中間で柔らかく
  function finish(s) {
    const { W, H } = s, out = new Uint8Array(s.rgb);
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      const i = y * W + x, id = s.id[i];
      if (id < 0 || !s.parts[id].ol) continue;
      let edge = 0;
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        const nx = x + dx, ny = y + dy;
        const j = nx < 0 || ny < 0 || nx >= W || ny >= H ? -1 : s.id[ny * W + nx];
        if (j < 0) edge = 1; else if (j < id && !edge) edge = 2;
      }
      if (!edge) continue;
      const m = s.parts[id].mat, c = edge === 1 ? m[3] : mix(m[3], m[2], 0.45);
      out.set(c, i * 3);
    }
    s.rgb = out; return s;
  }

  function toCanvas(s) {
    const c = document.createElement('canvas'); c.width = s.W; c.height = s.H;
    const g = c.getContext('2d'), im = g.createImageData(s.W, s.H);
    for (let i = 0; i < s.W * s.H; i++) if (s.id[i] >= 0) im.data.set([s.rgb[i * 3], s.rgb[i * 3 + 1], s.rgb[i * 3 + 2], 255], i * 4);
    g.putImageData(im, 0, 0); return c;
  }

  return { ramp, hash, hex2rgb, ellipse, capsule, poly, rect, or, and, minus, mirror, mirrorPts, fuzzy,
           sprite, setTf, fill, stroke, stamp, finish, toCanvas };
})();
