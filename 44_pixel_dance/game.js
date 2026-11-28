// game.js — 草原で鬼ごっこ(動きは Zig の wasm、絵と画面はここ)。丘の登りは遅く、下りは速い。矢印キー/WASD で動く。
const LW = 320, LH = 200, R = Math.PI / 180;
const cv = document.getElementById('cv'), g = cv.getContext('2d');
cv.width = LW; cv.height = LH; g.imageSmoothingEnabled = false;

// ── 動きと地形は Zig(zig/game.zig → wasm)。ここは数字を渡して、状態を読むだけ
const wasm = new WebAssembly.Instance(new WebAssembly.Module(Uint8Array.from(atob(GAME_WASM), c => c.charCodeAt(0)))).exports;
const mem = () => wasm.memory.buffer;
{
  const cfg = new Float32Array(mem(), wasm.cfg.value, 512);
  cfg.set([WORLD.w, WORLD.h, SLOPE.k, SLOPE.min, SLOPE.max, SPEED.player, SPEED.cpu, RULE.tagDist, RULE.freeze, HILLS.length, TREES.length]);
  cfg.set(HILLS.flatMap(o => [o.x, o.y, o.H, o.s]), 11);
  cfg.set(TREES.flat(), 11 + HILLS.length * 4);
  wasm.init();
}
const out = () => new Float32Array(mem(), wasm.out.value, 32);
const terrain = (x, y) => ({ h: wasm.heightAt(x, y) });

// 草原の絵は Zig が1画素ずつ塗る。草の点と花だけここで足す
const ground = document.createElement('canvas'); ground.width = WORLD.w; ground.height = WORLD.h;
{
  const c = ground.getContext('2d'), p = wasm.bakeGround();
  c.putImageData(new ImageData(new Uint8ClampedArray(mem(), p, WORLD.w * WORLD.h * 4).slice(), WORLD.w, WORLD.h), 0, 0);
  let seed = 11; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  for (let n = 0; n < 2600; n++) { c.fillStyle = rnd() < 0.5 ? 'rgba(130,205,110,.7)' : 'rgba(60,130,60,.5)'; c.fillRect(rnd() * WORLD.w, rnd() * WORLD.h, 2, 1); }
  for (let n = 0; n < 120; n++) { c.fillStyle = ['#f4e04a', '#fff', '#f08aa0'][n % 3]; c.fillRect(rnd() * WORLD.w, rnd() * WORLD.h, 2, 2); }
}

// ── 絵(スプライト)キャッシュ: キャラ × コマ × 8方向
const cache = {};
function sprite(ck, i, yaw) {
  const key = ck + i + ':' + yaw; if (cache[key]) return cache[key];
  const c = document.createElement('canvas'); c.width = c.height = 48;
  c.getContext('2d').putImageData(new ImageData(makeSprite(CHARS[ck], runPose(i, yaw, 'soft'), {}), 48, 48), 0, 0);
  return (cache[key] = c);
}

// ── 状態(Zig の out 配列から)。P = あなた、C = ともだち
const P = { who: 'player' }, C = { who: 'cpu' };
let oni = P, msg = '', msgT = 0, swaps = 0;
const keys = {};
addEventListener('keydown', e => { keys[e.key.toLowerCase()] = true; if (e.key.startsWith('Arrow')) e.preventDefault(); });
addEventListener('keyup', e => { keys[e.key.toLowerCase()] = false; });

function update(dt) {
  const ix = (keys.d || keys.arrowright ? 1 : 0) - (keys.a || keys.arrowleft ? 1 : 0);
  const iy = (keys.s || keys.arrowdown ? 1 : 0) - (keys.w || keys.arrowup ? 1 : 0);
  wasm.update(dt, ix, iy);
  const o = out();
  [P, C].forEach((a, i) => { const k = i * 8; Object.assign(a, { x: o[k], y: o[k + 1], yaw: o[k + 2], phase: o[k + 3], moving: o[k + 4] > 0, freeze: o[k + 5], oniTime: o[k + 6], sp: o[k + 7] }); });
  oni = o[16] === 0 ? P : C; msgT = Math.max(0, msgT - dt);
  if (o[17] !== swaps) { swaps = o[17]; msg = oni === P ? 'つかまった! あなたが鬼' : 'タッチ! 相手が鬼'; msgT = 1.5; }
}

// ── 描画
function tree(x, y, s) {
  const h = terrain(x, y).h, by = y - h;
  g.fillStyle = 'rgba(0,0,0,.28)'; g.beginPath(); g.ellipse(x, y, 13 * s, 4 * s, 0, 0, 7); g.fill();
  g.fillStyle = '#6a4528'; g.fillRect(x - 2 * s | 0, by - 14 * s | 0, 4 * s | 0, 14 * s | 0);
  for (const [dx, dy, r, c] of [[0, -28, 14, '#2f7a3a'], [-8, -22, 10, '#2f7a3a'], [8, -22, 10, '#2f7a3a'], [-3, -32, 8, '#4aa04e']]) {
    g.fillStyle = c; g.beginPath(); g.arc(x + dx * s, by + dy * s, r * s, 0, 7); g.fill();
  }
}
function person(a) {
  const h = terrain(a.x, a.y).h, i = a.moving ? Math.floor(a.phase / 6) % 6 : 0;
  g.fillStyle = 'rgba(0,0,0,.28)'; g.beginPath(); g.ellipse(a.x, a.y + 4, 9, 3, 0, 0, 7); g.fill();
  g.drawImage(sprite(CHAR_OF[a.who], i, a.yaw), Math.round(a.x - 24), Math.round(a.y - h - 43));
  if (a === oni) {                                        // 鬼の目印: 頭の上の赤い三角
    const bob = Math.sin(performance.now() / 150) * 1.5, tx = Math.round(a.x), ty = Math.round(a.y - h - 50 + bob);
    g.fillStyle = a.freeze > 0 ? '#ffd23a' : '#e03a3a'; g.beginPath(); g.moveTo(tx - 4, ty - 5); g.lineTo(tx + 4, ty - 5); g.lineTo(tx, ty + 1); g.fill();
  }
}
function draw() {
  const camX = Math.max(0, Math.min(WORLD.w - LW, P.x - LW / 2)), camY = Math.max(0, Math.min(WORLD.h - LH, P.y - 20 - LH / 2));
  g.setTransform(1, 0, 0, 1, -Math.round(camX), -Math.round(camY));
  g.drawImage(ground, 0, 0);
  const items = [...TREES.map(([x, y, s]) => ({ y, f: () => tree(x, y, s) })), ...[P, C].map(a => ({ y: a.y, f: () => person(a) }))];
  items.sort((a, b) => a.y - b.y).forEach(o => o.f());
  g.setTransform(1, 0, 0, 1, 0, 0);
  const fx = C.x - camX, fy = C.y - camY - 20, m = 14;       // ともだちが画面の外なら、縁に矢印で方向を出す
  if (fx < 0 || fx > LW || fy < 0 || fy > LH) {
    const cx = LW / 2, cy = LH / 2, ang = Math.atan2(fy - cy, fx - cx);
    const t = Math.min((LW / 2 - m) / Math.abs(Math.cos(ang) || 1e-6), (LH / 2 - m) / Math.abs(Math.sin(ang) || 1e-6));
    g.save(); g.translate(Math.round(cx + Math.cos(ang) * t), Math.round(cy + Math.sin(ang) * t)); g.rotate(ang);
    g.fillStyle = '#fff'; g.beginPath(); g.moveTo(8, 0); g.lineTo(-5, -7); g.lineTo(-5, 7); g.fill();
    g.fillStyle = oni === C ? '#e03a3a' : '#4f7be0'; g.beginPath(); g.moveTo(6, 0); g.lineTo(-3, -5); g.lineTo(-3, 5); g.fill(); g.restore();
  }
  const slope = P.moving ? (P.sp < 0.9 ? '↗ 登り(遅い)' : P.sp > 1.1 ? '↘ 下り(速い)' : '') : '';
  document.getElementById('hud').textContent =
    `鬼: ${oni === P ? 'あなた' : 'ともだち'}　あなたが鬼だった時間 ${P.oniTime.toFixed(1)}s / ともだち ${C.oniTime.toFixed(1)}s　${slope}　${msgT > 0 ? msg : ''}`;
}

let last = performance.now();
(function loop(now) { update(Math.min(0.05, (now - last) / 1000)); last = now; draw(); requestAnimationFrame(loop); })(last);
function fit() { const s = Math.max(1, Math.floor(Math.min(innerWidth / LW, (innerHeight - 70) / LH))); cv.style.width = LW * s + 'px'; cv.style.height = LH * s + 'px'; }
addEventListener('resize', fit); fit();
