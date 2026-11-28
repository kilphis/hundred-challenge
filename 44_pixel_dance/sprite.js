// sprite.js — 48x48 のドット絵を関数だけで描く(ライブラリなし)。
//
//   makeSprite(キャラ, ポーズ)        … 1つの関数: 5つを呼んで、陰影と輪郭を後からまとめてつける
//     ├ drawLegs  (s, ch, p)          … 脚・靴下・靴
//     ├ drawSkirt (s, ch, p)          … スカート(プリーツ/フレア、揺れ)
//     ├ drawBody  (s, ch, p)          … 首・胴・腕・手・襟・リボン
//     ├ drawHead  (s, ch, p)          … 顔・耳・目・頬・口
//     └ drawHair  (s, ch, p)          … 後ろ髪(奥)と前髪(手前)
//
// 工夫:
//  1. 形はすべて「点が中に入るか」の判定関数(楕円・カプセル・多角形)。画素の中心で判定する。
//  2. Zバッファ: 画素ごとに奥行き z を持ち、手前のときだけ上書き。描く順番を気にしなくてよい。
//     髪は1つの関数で「奥(z=0)の後ろ髪」と「手前(z=6)の前髪」を両方描ける。
//  3. 陰影は後処理: 左上から光。左上が別の部品なら明るく、右下が別の部品なら暗く、
//     手前の部品と接する画素は落ち影で暗く。各部品は「ベタ塗り」で描くだけでよい。
//  4. 輪郭も後処理: 空の画素で隣が埋まっていたら、その隣の色を暗くした色で塗る(色つき輪郭)。

const W = 48, H = 48;
const PART = { legs: 1, skirt: 2, body: 3, head: 4, hair: 5 };

function newSprite() {
  return {
    col: new Int32Array(W * H).fill(-1),   // 0xRRGGBB、-1 は空
    z: new Int8Array(W * H).fill(-128),
    part: new Uint8Array(W * H),
    flat: new Uint8Array(W * H),           // 1 = 陰影をつけない(目・口・ハイライト)
  };
}

function put(s, x, y, color, z, part, flat = 0) {
  x = Math.floor(x); y = Math.floor(y);
  if (x < 0 || y < 0 || x >= W || y >= H) return;
  const i = y * W + x;
  if (z < s.z[i]) return;
  s.col[i] = color; s.z[i] = z; s.part[i] = part; s.flat[i] = flat;
}

// ---- 形(判定関数) ----
const ellipse = (cx, cy, rx, ry) => (x, y) => ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1;
const capsule = (a, b, r) => (x, y) => {
  const dx = b.x - a.x, dy = b.y - a.y, L = dx * dx + dy * dy || 1;
  const t = Math.max(0, Math.min(1, ((x - a.x) * dx + (y - a.y) * dy) / L));
  const ex = a.x + dx * t - x, ey = a.y + dy * t - y;
  return ex * ex + ey * ey < r * r;
};
const poly = pts => (x, y) => {              // 偶奇規則
  let inside = false;
  for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    const [xi, yi] = pts[i], [xj, yj] = pts[j];
    if ((yi > y) !== (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) inside = !inside;
  }
  return inside;
};
const and = (...fs) => (x, y) => fs.every(f => f(x, y));

// 判定関数の内側を全部塗る
function fill(s, shape, color, z, part, flat = 0) {
  for (let y = 0; y < H; y++)
    for (let x = 0; x < W; x++)
      if (shape(x + 0.5, y + 0.5)) put(s, x, y, color, z, part, flat);
}

const lerp = (a, b, t) => ({ x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t });
// 向き(run.js の yaw)。頭は半径 r の円柱とみなし、正面から phi 度の点が yaw 回ると
// 画面で中心から dx ずれ、c = cos が負なら裏側(見えない)。yaw が無いポーズは正面 = 今までと同じ絵
const RAD = Math.PI / 180;
const onHead = (phi, yaw, r) => ({ dx: r * Math.sin((phi + yaw) * RAD), c: Math.cos((phi + yaw) * RAD) });
const shiftOn = (u, yaw, r) => { const phi = Math.asin(u / r) / RAD; return Math.round(onHead(phi, yaw, r).dx - u); };
const depth = (...q) => q.reduce((a, b) => a + (b.d || 0), 0) / q.length;   // 関節の手前への奥行きの平均
function scale(c, f) {
  const r = Math.min(255, ((c >> 16) & 255) * f), g = Math.min(255, ((c >> 8) & 255) * f),
        b = Math.min(255, (c & 255) * f);
  return (r << 16) | (g << 8) | b;
}

// ============ 5つの関数 ============

function drawLegs(s, ch, p) {
  const c = ch.pal, Z = 1, P = PART.legs;
  const upper = ch.legwear === 'tights' ? c.legs : c.skin;
  const toe = Math.sin((p.yaw || 0) * RAD) * 0.8;        // 横向きではつま先が前へ出る
  for (const [h, k, f] of [[p.hipL, p.knL, p.ftL], [p.hipR, p.knR, p.ftR]]) {
    const z = depth(h, k, f) < -1 ? Z - 1 : Z;            // 奥の脚は手前の脚の後ろ
    fill(s, capsule(h, k, 1.6), upper, z, P);
    fill(s, capsule(k, f, 1.5), c.legs, z, P);           // 膝から下: 靴下 or タイツ
    fill(s, ellipse(f.x + toe, f.y + 0.6, 2.1, 1.3), c.shoes, z + 1, P);
  }
}

function drawSkirt(s, ch, p) {
  const k = ch.skirt, c = ch.pal, top = p.waist.y, Z = 3, P = PART.skirt;
  for (let y = top; y <= top + k.len + 1; y++) {
    const t = Math.min(1, (y + 0.5 - top) / k.len);
    const cx = p.waist.x + p.sway * t * t;                // 裾ほど大きくずれる = 揺れ
    const half = p.waist.w + k.flare * Math.pow(t, 0.8);  // 下に向かって広がる
    const panel = x => Math.floor(((x + 0.5 - cx) / half + 1) / 2 * k.folds);
    for (let x = 0; x < W; x++) {
      if (Math.abs((x + 0.5 - cx) / half) >= 1) continue;
      const n = panel(x);
      const hem = top + k.len + (n % 2 === 0 ? 1 : 0);   // 布の山ごとに裾を1段ずらす
      if (y >= hem) continue;
      let col = c.skirt;
      if (y === top) col = c.band;
      else if (k.hemBand && y === hem - 1) col = c.band;
      else if (k.style === 'pleat' && t > 0.25 && n !== panel(x - 1)) col = scale(c.skirt, 0.72);
      else if (k.style === 'flare' && t > 0.5 && n % 2 === 1) col = scale(c.skirt, 0.86);
      put(s, x, y, col, Z, P);
    }
  }
}

function drawBody(s, ch, p) {
  const c = ch.pal, Z = 2, P = PART.body, hx = p.head.x;
  const neckTop = { x: hx, y: p.head.y + 5 }, neckBot = { x: (p.shL.x + p.shR.x) / 2, y: p.shL.y };
  fill(s, capsule(neckTop, neckBot, 1.7), c.skin, Z, P);
  const w = p.waist, ch2 = p.chest;                    // chest があれば胴の上端はそれ(横向きでも厚みを残す)
  const top = ch2 ? [[ch2.x - ch2.w - 0.5, ch2.y - 1], [ch2.x + ch2.w + 0.5, ch2.y - 1]]
                  : [[p.shL.x - 0.5, p.shL.y - 1], [p.shR.x + 0.5, p.shR.y - 1]];
  fill(s, poly([...top, [w.x + w.w, w.y + 1], [w.x - w.w, w.y + 1]]), c.top, Z, P);
  // 胸の飾りは胴の前面に付く: 向きで前へずれ、横幅は cos で縮み、背中側からは見えない
  const yw = (p.yaw || 0) * RAD, fc = Math.cos(yw);
  if (fc > 0.25) {
    const mx = neckBot.x + 2.8 * Math.sin(yw), my = (ch2 ? ch2.y : p.shL.y) - 1;
    const X = (dx, dy) => [mx + dx * fc, my + dy];
    // 襟ぐり(肌のV字)
    fill(s, poly([X(-2.5, 0), X(2.5, 0), X(0, 2.8)]), c.skin, Z + 1, P);
    if (ch.ribbon) {                                   // A: 胸元のリボン
      fill(s, poly([X(0, 1.6), X(-3.4, 0.2), X(-3.4, 3.2)]), c.ribbon, Z + 2, P);
      fill(s, poly([X(0, 1.6), X(3.4, 0.2), X(3.4, 3.2)]), c.ribbon, Z + 2, P);
      fill(s, ellipse(mx, my + 1.7, 0.9, 0.9), scale(c.ribbon, 0.75), Z + 3, P, 1);
    } else {                                           // B: 白い丸襟とボタン
      fill(s, poly([X(-3.5, 0), X(0, 0), X(-0.5, 3), X(-3, 2.2)]), c.collar, Z + 2, P);
      fill(s, poly([X(3.5, 0), X(0, 0), X(0.5, 3), X(3, 2.2)]), c.collar, Z + 2, P);
    }
    if (ch.buttons) for (const by of [my + 4, my + 6]) put(s, Math.floor(mx), by, c.ribbon, Z + 2, P, 1);
  }
  // 腕: 半袖は肘の手前で肌に、長袖は手首まで
  for (const [sh, el, hd] of [[p.shL, p.elL, p.hdL], [p.shR, p.elR, p.hdR]]) {
    const A = hd.y < sh.y - 4 ? 7 : depth(sh, el, hd) < -1.5 ? 1 : 4;   // 上げた腕は顔より手前、奥の腕は胴の後ろ
    fill(s, ellipse(sh.x, sh.y + 0.5, 2.2, 2), c.sleeve, A, P);
    if (ch.sleeves === 'short') {
      const m = lerp(sh, el, 0.55);
      fill(s, capsule(sh, m, 1.9), c.sleeve, A, P);
      fill(s, capsule(m, el, 1.5), c.skin, A, P);
      fill(s, capsule(el, hd, 1.4), c.skin, A, P);
    } else {
      fill(s, capsule(sh, el, 1.7), c.sleeve, A, P);
      fill(s, capsule(el, hd, 1.6), c.sleeve, A, P);
      fill(s, capsule(lerp(el, hd, 0.8), hd, 1.6), c.collar, A, P);   // 袖口
    }
    fill(s, ellipse(hd.x, hd.y + 0.8, 1.5, 1.6), c.skin, A, P);
  }
}

function drawHead(s, ch, p) {
  const c = ch.pal, Z = 5, P = PART.head, hx = p.head.x, hy = p.head.y;
  // 顔: 楕円の下半分を少しすぼめてあごにする
  fill(s, (x, y) => {
    const dy = (y - hy) / 7, k = 1 - 0.2 * Math.max(0, dy);
    return ((x - hx) / (6.5 * k)) ** 2 + dy * dy <= 1;
  }, c.skin, Z, P);
  // 耳は顔の真横(±90度)。向きで中心へ寄り、横を向くと髪より手前に出る
  const hw = p.headYaw || 0, turned = Math.abs(Math.sin(hw * RAD)) > 0.3;
  for (const k of [-1, 1]) {
    const e = onHead(k * 90, hw, 6.6);
    if (e.c > -0.3) fill(s, ellipse(hx + e.dx, hy + 1.5, 1.1, 1.6), c.skin, turned ? 10 : Z - 1, P);
  }
  // 目: 左を作って、中心線で折り返す(x → 2hx-1-x)。ハイライトは両目とも左上
  // 向きがあると顔の円柱の上をすべり、端へ行くほど細く(1列)、裏へ回ると消える
  const D = 7, L = p.look, eyeL = hx - 4;
  const eyeR = 2 * hx - 2 - eyeL;
  for (const [ix0, outer, u] of [[eyeL, -1, -3], [eyeR, 2, 3]]) {
    const e = onHead(Math.asin(u / 6) / RAD, hw, 6);
    if (e.c < 0.25) continue;
    const ix = ix0 + shiftOn(u, hw, 6), thin = e.c < 0.6;
    for (const dx of thin ? [0] : [0, 1, outer]) put(s, ix + dx + L, hy, c.lash, D, P, 1);
    for (const dy of [1, 2]) for (const dx of thin ? [0] : [0, 1]) put(s, ix + dx + L, hy + dy, c.eye, D, P, 1);
    if (!thin) put(s, ix + L, hy + 1, 0xffffff, D, P, 1);
  }
  for (const [pair, u] of [[[-5, -4], -4], [[3, 4], 4]]) {
    if (onHead(Math.asin(u / 5.2) / RAD, hw, 5.2).c < 0.2) continue;
    for (const dx of pair) put(s, hx + dx + shiftOn(u, hw, 5.2), hy + 3, c.blush, D, P, 1);
  }
  const m = onHead(0, hw, 3.9), mx = Math.round(m.dx);      // 口(あごの幅 3.9 の円柱の正面)
  if (m.c < -0.05) return;
  if (p.mouth === 'open') {
    put(s, hx - 1 + mx, hy + 4, scale(c.mouth, 0.7), D, P, 1); put(s, hx + mx, hy + 4, scale(c.mouth, 0.7), D, P, 1);
    put(s, hx - 1 + mx, hy + 5, 0xe88a8a, D, P, 1); put(s, hx + mx, hy + 5, 0xe88a8a, D, P, 1);
  } else {
    put(s, hx - 1 + mx, hy + 5, c.mouth, D, P, 1); put(s, hx + mx, hy + 5, c.mouth, D, P, 1);
  }
}

// 髪は4つのパーツを数字で決める(defs.js の HAIR_PRESETS / BANGS_PRESETS、または ch.hairP)。
//   back : len(頭の中心から下へ。7以下は頭の丸をその高さで切る=ボブ、8以上で下へ伸びる)・width・spread・tips
//   tail : count(0/1/2)・side(-1左/1右)・rootY・len・thick   … 根元→中間→先の2本のカプセル
//   bangs: base・slope(0=ぱっつん)・jag・period             … 前髪の下の縁 y = 関数(x)
//   side : len・thick                                       … 顔の横に垂れる髪
function hairParams(ch) {
  return ch.hairP || { ...HAIR_PRESETS[ch.hair], bangs: BANGS_PRESETS[ch.bangs] };
}

function drawHair(s, ch, p) {
  const c = ch.pal, P = PART.hair, hx = p.head.x, hy = p.head.y, sw = p.hairSway;
  const BACK = 0, FRONT = 6, OVER = 9, h = hairParams(ch);
  // 向き: 耳の線(画面 x = ear)より後頭部側の髪は、顔より手前(OVER)に描く。向こう向きなら頭ぜんぶ
  const hw = (p.headYaw || 0) * RAD, sy = Math.sin(hw), cy = Math.cos(hw);
  const turned = cy < 0.92, sg = sy >= 0 ? 1 : -1, ear = hx - sg * 6.6 * cy;
  const behind = x => turned && (cy < -0.92 || sg * (x - ear) < 0);
  // --- 後ろ髪(体より奥。向こう向きでは体より手前) ---
  const bk = h.back, bottom = hy + bk.len, cap = ellipse(hx - sy, hy - 0.5, bk.width + 0.2, bk.width + 0.2);
  const capIn = (x, y) => cap(x, y) && y < bottom;
  fill(s, (x, y) => capIn(x, y) && !behind(x), c.hair, BACK, P);
  fill(s, (x, y) => capIn(x, y) && behind(x), c.hair, OVER, P);
  const bx = hx - 2 * sy, bw = bk.width * (0.55 + 0.45 * Math.abs(cy));   // 横からは細く、後ろに下がる
  if (bk.len > 7) fill(s, (x, y) => {
    const t = (y - hy) / bk.len;
    if (t < 0 || t > 1) return false;
    const tips = bk.tips > 0 && Math.floor(x) % bk.tips === 0 ? 1 : 0;   // 毛先をぎざぎざに
    return Math.abs(x - (bx + sw * t * t)) < bw + bk.spread * t && y < bottom - tips;
  }, c.hair, cy < -0.2 ? OVER : BACK, P);
  // --- 尻尾(片側 or 両側)。根元は頭の横(±90度)、手前側に来たら頭より手前 ---
  const tl = h.tail;
  const sides = tl.count >= 2 ? [-1, 1] : tl.count === 1 ? [tl.side] : [];
  for (const sd of sides) {
    const r = onHead(sd * 90, p.headYaw || 0, 6.5), z = r.c > 0.3 ? OVER : BACK;
    const root = { x: hx + r.dx, y: hy + tl.rootY };
    const mid = { x: root.x + sd * 4 * cy + sw * 0.5, y: root.y + tl.len * 8 / 15 };
    const tip = { x: mid.x - sd * cy + sw * 0.5, y: mid.y + tl.len * 7 / 15 };
    fill(s, capsule(root, mid, tl.thick), c.hair, z, P);
    fill(s, capsule(mid, tip, tl.thick * 0.65), c.hair, z, P);
    if (r.c > -0.3) fill(s, ellipse(root.x, root.y, 1.4, 1.4), c.ribbon, turned ? 11 : FRONT + 1, P);   // 髪ゴム
  }
  // --- 前髪(顔より手前)。下の縁を関数で決める。向こう向きでは描かない ---
  const bg = h.bangs, fx = hx + 1.2 * sy;
  const edge = x => hy + bg.base + Math.max(0, Math.min(3, Math.round(-(x - fx) * bg.slope)))
                  + bg.jag * (Math.floor(x / bg.period) % 2);
  if (cy > -0.35) fill(s, and(ellipse(fx, hy - 1.5, 7.4, 7.2), (x, y) => y < edge(x)), c.hair, FRONT, P);
  // --- 横髪(顔の真横から垂れる。裏へ回ったら描かない) ---
  const sd = h.side;
  if (sd.len > 0) for (const k of [-1, 1]) {
    const o = onHead(k * 90, p.headYaw || 0, 6.3 + (sd.thick - 1.4) * 0.6);
    if (o.c < -0.3) continue;
    const x0 = hx + o.dx;
    fill(s, capsule({ x: x0, y: hy - 2 }, { x: x0 + k * 0.5 * cy + sw * 0.3, y: hy + sd.len }, sd.thick),
         c.hair, turned ? 10 : FRONT, P);
  }
  // 天使の輪: 頭頂からの距離が一定の帯だけ明るく
  fill(s, (x, y) => {
    const d = Math.hypot(x - fx, (y - hy + 1.5) * 1.05) / 7.3;
    return d > 0.56 && d < 0.72 && y < hy - 3.5 && Math.abs(x - fx) < 5 && (Math.floor(x) + Math.floor(y)) % 4 !== 0;
  }, c.hairHi, turned ? 11 : FRONT, P, 1);
}

// ============ 1つの関数 ============
// on: 5つの関数それぞれを使うか / shade・outline: 後処理 / view: 'color' か 'part'(どの関数が描いたか)

const FUNCS = [drawLegs, drawSkirt, drawBody, drawHead, drawHair];
const PART_COLORS = [0, 0x4a7fd4, 0xd4484a, 0x4aa86a, 0xe09a3a, 0x8a5ac8];

function makeSprite(ch, pose, opt = {}) {
  const { on = [1, 1, 1, 1, 1], shade = true, outline = true, view = 'color' } = opt;
  const s = newSprite();
  FUNCS.forEach((f, i) => { if (on[i]) f(s, ch, pose); });

  const at = (x, y) => (x < 0 || y < 0 || x >= W || y >= H) ? -1 : y * W + x;
  const base = view === 'part' ? Array.from(s.part, (q, i) => s.col[i] < 0 ? -1 : PART_COLORS[q]) : s.col;
  const out = Int32Array.from(base);

  if (shade) for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const i = at(x, y);
    if (base[i] < 0 || s.flat[i]) continue;
    const other = (dx, dy) => { const j = at(x + dx, y + dy); return j < 0 || s.col[j] < 0 || s.part[j] !== s.part[i]; };
    const over = (dx, dy) => { const j = at(x + dx, y + dy); return j >= 0 && s.col[j] >= 0 && s.part[j] !== s.part[i] && s.z[j] > s.z[i]; };
    let f = 1;
    if (other(-1, -1) && !over(-1, -1)) f = 1.14;               // 光の当たる縁
    if (other(1, 1)) f = 0.8;                                   // 影の縁
    if (over(0, -1) || over(-1, 0) || over(1, 0) || over(0, 1)) f = Math.min(f, 0.66);  // 落ち影
    out[i] = scale(base[i], f);
  }

  if (outline) for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const i = at(x, y);
    if (base[i] >= 0) continue;
    let best = -1, bz = -999;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const j = at(x + dx, y + dy);
      if (j >= 0 && base[j] >= 0 && s.z[j] > bz) { bz = s.z[j]; best = j; }
    }
    if (best >= 0) out[i] = scale(base[best], 0.32);
  }

  const rgba = new Uint8ClampedArray(W * H * 4);
  for (let i = 0; i < W * H; i++) {
    if (out[i] < 0) continue;
    rgba[i * 4] = (out[i] >> 16) & 255; rgba[i * 4 + 1] = (out[i] >> 8) & 255;
    rgba[i * 4 + 2] = out[i] & 255; rgba[i * 4 + 3] = 255;
  }
  return rgba;
}
