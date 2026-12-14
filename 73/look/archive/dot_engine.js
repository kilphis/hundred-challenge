// ドット絵の小さな道具。1ピクセル = 「素材(material)」と「色の段(tone)」の2つだけを持つ。
//   tone: 0 ハイライト / 1 地の色 / 2 影 / 3 濃い影 / 4 輪郭線
// 影は3種類。どれも tone を上げるだけなので、段を切り替えれば「影なし」にも戻せる。
//   (1) 面の影 … part() が、光の反対側(右下)の縁を tone 2 にする
//   (2) 落ちる影 … cast() が、手前のパーツの形を少しずらして、奥のパーツに影を落とす(前髪→おでこ、あご→首)
//   (3) 床・壁の影 … ground() が足元に楕円を、drop() が壁に人影を落とす
(function () {
  // [ハイライト, 地, 影, 濃い影, 輪郭]  影は紫寄りに色相をずらしてある
  const RAMPS = {
    skin:  ['#fff0e4', '#fde3d3', '#f1bcae', '#d68f9a', '#7a3f4f'],
    hair:  ['#5b609a', '#2f3252', '#222440', '#171829', '#0d0e1a'],
    uni:   ['#3a4777', '#232c52', '#182040', '#0f1530', '#080b1a'],
    skirt: ['#7378ad', '#535a8f', '#3d4272', '#2b2f55', '#161933'],
    white: ['#ffffff', '#f6f3ee', '#d6d2e4', '#a9a5c6', '#58547a'],
    ribbon:['#ea6178', '#c93f56', '#963048', '#64203a', '#37101f'],
    shoe:  ['#76616d', '#46374a', '#33283b', '#221a2a', '#110c16'],
    iris:  ['#7fe3d9', '#37a79f', '#217570', '#144d50', '#0c2c30'],
    eyew:  ['#ffffff', '#fffdf8', '#ece6f0', '#cfc6dd', '#6b6080'],
    line:  ['#4a3340', '#3a2a35', '#2c202b', '#2c202b', '#1b121a'],
    blush: ['#fabcbc', '#f6a5a5', '#e58b94', '#cc7280', '#8e4658'],
    wall:  ['#5b5180', '#463d68', '#392f55', '#2a2340', '#16112a'],
    floor: ['#8a82a4', '#766e92', '#625a7c', '#4a4262', '#262038'],
    gpost: ['#aeb4cc', '#7d839f', '#5a5f7c', '#3d415c', '#1f2236'],
    gred:  ['#ff8a8f', '#e5505a', '#ae3549', '#74233a', '#3d1020'],
    frame: ['#e8dcc0', '#c9b894', '#9c8a6c', '#6e5e4a', '#3a2e24'],
    panel: ['#2a2540', '#1f1b33', '#171428', '#100e1e', '#08070f'],
  };
  const NAMES = Object.keys(RAMPS), MI = Object.fromEntries(NAMES.map((n, i) => [n, i]));
  const RGB = NAMES.map(n => RAMPS[n].map(h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16))));

  // 形(判定関数)。(x,y) はピクセルの中心座標
  const E = (cx, cy, rx, ry) => (x, y) => ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1;
  const R = (x0, y0, w, h) => (x, y) => x >= x0 && x < x0 + w && y >= y0 && y < y0 + h;
  const OR = (...f) => (x, y) => f.some(g => g(x, y));
  const AND = (a, b) => (x, y) => a(x, y) && b(x, y);
  const SUB = (a, b) => (x, y) => a(x, y) && !b(x, y);
  const TRAP = (cx, y0, y1, w0, w1) => (x, y) => y >= y0 && y < y1 && Math.abs(x - cx) <= (w0 + (w1 - w0) * (y - y0) / (y1 - y0)) / 2;
  const SEG = (ax, ay, bx, by, t) => (x, y) => {
    const dx = bx - ax, dy = by - ay, k = Math.max(0, Math.min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy || 1)));
    return Math.hypot(x - ax - k * dx, y - ay - k * dy) <= t / 2;
  };

  class Pix {
    // shade: 0 影なし / 1 面の影+落ちる影 / 2 +足元の影 / 3 +壁の影    ol: 輪郭線
    constructor(W, H, shade, ol, pal = {}) {
      Object.assign(this, { W, H, shade, ol, clip: null });
      // pal = { 素材名: [5色] } で、この絵だけ色を差し替える(キャラの色違いに使う)
      this.rgb = NAMES.map((n, i) => pal[n] ? pal[n].map(h => [1, 3, 5].map(k => parseInt(h.slice(k, k + 2), 16))) : RGB[i]);
      this.m = new Int16Array(W * H).fill(-1); this.t = new Uint8Array(W * H).fill(1); this.c = new Uint8Array(W * H);
    }
    put(x, y, mat, tone = 1, ch = 1) {
      const k = this.clip;
      if (x < 0 || y < 0 || x >= this.W || y >= this.H || (k && (x < k[0] || y < k[1] || x >= k[2] || y >= k[3]))) return;
      const i = y * this.W + x;
      this.m[i] = MI[mat]; this.t[i] = tone === 4 ? 4 : (this.shade ? tone : 1); this.c[i] = ch;
    }
    // 形を塗る。bbox の中心からの向きで「右下ほど影」にする。返り値は塗った画素の集合(cast に渡す)
    part(mat, test, o = {}) {
      const { W, H } = this, pts = []; let x0 = W, x1 = -1, y0 = H, y1 = -1;
      for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) if (test(x + .5, y + .5)) {
        pts.push([x, y]); x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y);
      }
      const set = new Set(); if (!pts.length) return set;
      const rx = (x1 - x0 + 1) / 2, ry = (y1 - y0 + 1) / 2, cx = (x0 + x1 + 1) / 2, cy = (y0 + y1 + 1) / 2;
      const L = o.L || [.7, .7], sh = o.sh ?? .45, dp = o.dp ?? 1.1, hi = o.hi ?? -.85;
      for (const [x, y] of pts) {
        const d = ((x + .5 - cx) / rx) * L[0] + ((y + .5 - cy) / ry) * L[1];
        let t = o.flat ? 1 : d > dp ? 3 : d > sh ? 2 : d < hi ? 0 : 1;
        if (o.tone != null) t = o.tone;
        this.put(x, y, mat, t, o.bg ? 0 : 1); set.add(y * W + x);
      }
      return set;
    }
    // set の形を (dx,dy) ずらした所のうち、set の外にある mats の画素を tone まで暗くする
    cast(set, dx, dy, mats, tone = 2) {
      if (this.shade < 1) return;
      const ids = mats.map(n => MI[n]), { W, H } = this, k = this.clip;
      for (const i of set) {
        const x = i % W + dx, y = ((i / W) | 0) + dy;
        if (x < 0 || y < 0 || x >= W || y >= H || (k && (x < k[0] || y < k[1] || x >= k[2] || y >= k[3]))) continue;
        const j = y * W + x;
        if (!set.has(j) && ids.includes(this.m[j]) && this.t[j] < tone) this.t[j] = tone;
      }
    }
    // 足元の影。中は濃く、縁は市松で溶かす
    ground(cx, cy, rx, ry) {
      if (this.shade < 2) return;
      for (let y = 0; y < this.H; y++) for (let x = 0; x < this.W; x++) {
        const i = y * this.W + x; if (this.m[i] !== MI.floor) continue;
        const d = ((x + .5 - cx) / rx) ** 2 + ((y + .5 - cy) / ry) ** 2, p = (x + y) & 1;
        const t = d <= .6 ? 3 : d <= 1 ? (p ? 3 : 2) : d <= 1.45 ? (p ? 2 : 0) : 0;
        if (t && this.t[i] < t) this.t[i] = t;
      }
    }
    // 壁に落ちる人影(光は左上)。近い所は濃く、遠い所は薄く
    drop(dx, dy) {
      if (this.shade < 3) return;
      const set = new Set(); for (let i = 0; i < this.c.length; i++) if (this.c[i]) set.add(i);
      this.cast(set, dx, dy, ['wall'], 2); this.cast(set, Math.round(dx * .4), Math.round(dy * .5), ['wall'], 3);
    }
    // 外側の輪郭。隣のパーツの色の「いちばん暗い色」で縁取る(黒一色にしない)
    outline() {
      if (!this.ol) return;
      const { W, H } = this, add = [], nb = [[1, 0], [-1, 0], [0, 1], [0, -1]];
      for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
        const i = y * W + x; if (this.c[i]) continue;
        for (const [a, b] of nb) { const X = x + a, Y = y + b; if (X >= 0 && Y >= 0 && X < W && Y < H && this.c[Y * W + X]) { add.push([i, this.m[Y * W + X]]); break; } }
      }
      for (const [i, m] of add) { this.m[i] = m; this.t[i] = 4; this.c[i] = 1; }
    }
    rgba() {
      const out = new Uint8ClampedArray(this.W * this.H * 4);
      for (let i = 0; i < this.m.length; i++) if (this.m[i] >= 0) { const c = this.rgb[this.m[i]][this.t[i]]; out.set([c[0], c[1], c[2], 255], i * 4); }
      return out;
    }
    ascii() {   // 確認用。小文字=地の色 大文字=影 #=輪郭
      const ch = { skin: 's', hair: 'h', uni: 'u', skirt: 'k', white: 'w', ribbon: 'r', shoe: 'o', iris: 'i', eyew: 'e', line: 'l', blush: 'b', wall: '.', floor: '_', gpost: 'p', gred: 'g', frame: 'f', panel: ':' };
      let s = '';
      for (let y = 0; y < this.H; y++) { for (let x = 0; x < this.W; x++) { const i = y * this.W + x, m = this.m[i]; if (m < 0) { s += ' '; continue; } const c = ch[NAMES[m]]; s += this.t[i] === 4 ? '#' : this.t[i] >= 2 ? c.toUpperCase() : c; } s += '\n'; }
      return s;
    }
  }
  globalThis.DotEngine = { Pix, E, R, OR, AND, SUB, TRAP, SEG };
})();
