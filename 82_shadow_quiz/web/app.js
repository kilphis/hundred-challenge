// 影の長さクイズ。計算は全部 Rust(quiz.wasm)。ここは画面と進行だけ。
import { NAMES, NOTES, MAX_MEASURES, ROUNDS, W_MAX, SWEEP_DEG_PER_SEC, EASY_POINTS } from './defs.js';

const $ = id => document.getElementById(id);
const { instance } = await WebAssembly.instantiate(await (await fetch('quiz.wasm')).arrayBuffer(), {});
const X = instance.exports;
const N = X.shape_count();

/** wasm の BUF から点を読む */
function points(count) {
  const f = new Float64Array(X.memory.buffer, X.buf_ptr(), count * 2);
  return Array.from({ length: count }, (_, i) => [f[2 * i], f[2 * i + 1]]);
}
const candPoints = id => points(X.cand_points(id));

// ---- 状態 ----
// mode: 'easy' = 光が自動で 0→180° 回り、W のグラフが自動で描かれる / 'hard' = 自分で測ってプロット
const st = { mode: 'easy', round: 0, total: 0, answer: -1, measures: [], hint: false, done: false, swept: -1, sweeping: false };
let raf = 0;

function newRound() {
  st.round++;
  st.answer = X.new_round((Math.random() * 4294967295) >>> 0);
  st.measures = []; st.hint = false; st.done = false;
  $('afterCard').hidden = true;
  $('msg').textContent = ''; $('msg').className = '';
  $('hintMsg').textContent = '';
  document.body.dataset.mode = st.mode;
  buildCands();
  if (st.mode === 'easy') startSweep(); else { stopSweep(); st.swept = -1; refresh(); }
}

/** 初心者モード: θ を 0→180° まで自動で動かし、通った分だけグラフを描く */
function startSweep() {
  cancelAnimationFrame(raf);
  st.swept = 0; st.sweeping = true; $('slider').value = 0;
  const t0 = performance.now();
  const step = now => {
    const d = Math.min(180, (now - t0) / 1000 * SWEEP_DEG_PER_SEC);
    st.swept = d; $('slider').value = Math.round(d);
    if (d >= 180) st.sweeping = false;
    refresh();
    if (st.sweeping) raf = requestAnimationFrame(step);
  };
  raf = requestAnimationFrame(step);
}
function stopSweep() { cancelAnimationFrame(raf); st.sweeping = false; }

function score(n, hint) {
  if (st.mode === 'easy') return EASY_POINTS;
  return Math.max(10, 100 - 12 * Math.max(0, n - 2) - (hint ? 25 : 0));
}

function refresh() {
  const easy = st.mode === 'easy';
  $('status').textContent = `第 ${st.round} / ${ROUNDS} 問　合計 ${st.total} 点`;
  $('left').textContent = easy ? '光が 0°〜180° を自動で回ります。終わったらスライダーで見返せます。' : `残り ${MAX_MEASURES - st.measures.length} 回測れる`;
  $('measure').disabled = st.done || st.measures.length >= MAX_MEASURES;
  $('hint').disabled = st.done || st.hint;
  $('slider').disabled = easy && st.sweeping;
  $('replay').disabled = st.sweeping;
  $('deg').textContent = $('slider').value;
  drawLight(); drawGraph();
}

// ---- 描画 ----
function setup(canvas) {
  const dpr = devicePixelRatio || 1, w = canvas.width, h = canvas.height;
  if (!canvas._ok) { canvas.width = w * dpr; canvas.height = h * dpr; canvas._ok = true; canvas._w = w; canvas._h = h; }
  const g = canvas.getContext('2d');
  g.setTransform(dpr, 0, 0, dpr, 0, 0); g.clearRect(0, 0, canvas._w, canvas._h);
  return g;
}
const line = (g, a, b, col, lw = 1, dash = []) => {
  g.strokeStyle = col; g.lineWidth = lw; g.setLineDash(dash);
  g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(b[0], b[1]); g.stroke(); g.setLineDash([]);
};

function drawLight() {
  const c = $('light'), g = setup(c);
  const deg = +$('slider').value, t = deg * Math.PI / 180, U = 95, cx = c._w / 2, cy = c._h / 2, off = 1.05;
  const u = [Math.cos(t), Math.sin(t)], n = [Math.sin(t), -Math.cos(t)];
  const P = (a, b) => [cx + (a * u[0] + b * n[0]) * U, cy - (a * u[1] + b * n[1]) * U]; // u 方向 a, n 方向 b
  const w = X.measure(deg);
  // 光線(影のところは箱で止まる)
  for (let s = -0.85; s <= 0.851; s += 0.17) {
    const blocked = Math.abs(s) <= w / 2;
    line(g, P(s, -off), P(s, blocked ? -0.32 : off), '#f59e0b', 1.2);
    if (!blocked) { const p = P(s, 0); g.fillStyle = '#f59e0b'; g.beginPath(); g.arc(p[0], p[1], 2, 0, 7); g.fill(); }
  }
  // 光源の矢印
  const a0 = P(0, -off - 0.18), a1 = P(0, -off + 0.02);
  line(g, a0, a1, '#b45309', 2); g.fillStyle = '#b45309'; g.font = '12px system-ui'; g.fillText('光', a0[0] + 6, a0[1] + 4);
  // 受ける線(目盛り 0.25 ごと)
  line(g, P(-0.95, off), P(0.95, off), '#64748b', 1.5);
  for (let k = -3; k <= 3; k++) { const p = P(k * 0.25, off), q = P(k * 0.25, off + 0.04); line(g, p, q, '#64748b', 1); }
  // 影
  line(g, P(-w / 2, off), P(w / 2, off), '#1d4ed8', 6);
  // 数字は動かない位置(左上)に出す。影の横に付けると回転につれて文字が飛び回る
  g.fillStyle = '#1d4ed8'; g.font = 'bold 15px system-ui'; g.fillText(`影の長さ W = ${w.toFixed(2)}`, 12, 22);
  // 隠れた箱
  const b = P(0, 0); g.fillStyle = '#334155'; g.beginPath(); g.arc(b[0], b[1], 0.32 * U, 0, 7); g.fill();
  g.fillStyle = '#fff'; g.font = 'bold 22px system-ui'; g.textAlign = 'center'; g.fillText('?', b[0], b[1] + 8); g.textAlign = 'start';
}

function drawGraph() {
  const c = $('graph'), g = setup(c);
  const L = 44, R = 14, T = 14, B = 34, pw = c._w - L - R, ph = c._h - T - B;
  const gx = d => L + d / 180 * pw, gy = w => T + ph - w / W_MAX * ph;
  g.font = '11px system-ui'; g.fillStyle = '#667085';
  for (let d = 0; d <= 180; d += 30) { line(g, [gx(d), T], [gx(d), T + ph], '#e5e9f0'); g.fillText(d + '°', gx(d) - 8, T + ph + 16); }
  for (let w = 0; w <= 1.4; w += 0.2) { line(g, [L, gy(w)], [L + pw, gy(w)], '#e5e9f0'); g.fillText(w.toFixed(1), 12, gy(w) + 4); }
  g.fillText('θ(光の向き)', L + pw / 2 - 30, c._h - 4);
  const cur = +$('slider').value;
  line(g, [gx(cur), T], [gx(cur), T + ph], '#93c5fd', 1, [4, 3]);
  // 答え合わせでは全部、初心者モードでは回った分だけ、本当の W(θ) を引く
  const upTo = st.done ? 180 : st.mode === 'easy' ? st.swept : -1;
  if (upTo >= 0) {
    g.strokeStyle = st.done ? '#15803d' : '#2563eb'; g.lineWidth = 2; g.beginPath();
    for (let d = 0; d <= upTo; d += 1) { const x = gx(d), y = gy(X.measure(d)); d ? g.lineTo(x, y) : g.moveTo(x, y); }
    g.stroke();
  }
  st.measures.forEach((m, i) => {
    g.fillStyle = '#2563eb'; g.beginPath(); g.arc(gx(m.deg), gy(m.w), 5, 0, 7); g.fill();
    g.fillStyle = '#1e3a8a'; g.fillText(String(i + 1), gx(m.deg) + 7, gy(m.w) - 6);
  });
}

function drawShape(canvas, pts, col = '#334155', fill = '#e2e8f0') {
  const g = setup(canvas), S = 70;
  g.translate(canvas._w / 2, canvas._h / 2);
  g.beginPath(); pts.forEach((p, i) => i ? g.lineTo(p[0] * S, -p[1] * S) : g.moveTo(p[0] * S, -p[1] * S));
  if (pts.length > 2) { g.closePath(); g.fillStyle = fill; g.fill(); }
  g.strokeStyle = col; g.lineWidth = pts.length > 2 ? 2 : 4; g.lineCap = 'round'; g.stroke();
}

// ---- 候補 ----
function buildCands() {
  const box = $('cands'); box.replaceChildren();
  for (let id = 0; id < N; id++) {
    const d = document.createElement('div'); d.className = 'card cand'; d.dataset.id = id; d.style.cursor = 'pointer';
    d.innerHTML = `<canvas width="120" height="80"></canvas><b>${NAMES[id]}</b><small></small>`;
    box.append(d);
    d.addEventListener('click', () => answer(id));
    drawShape(d.querySelector('canvas'), candPoints(id));
  }
}

function answer(id) {
  if (st.done) return;
  const easy = st.mode === 'easy';
  if (easy ? st.sweeping : !st.measures.length) { $('msg').textContent = easy ? '光が回り終わってから答えてください。' : 'まず1回は測ってから答えてください。'; $('msg').className = 'ng'; return; }
  st.done = true; stopSweep();
  const ok = id === st.answer, n = st.measures.length, pts = score(n, st.hint), got = ok ? pts : 0;
  st.total += got;
  document.querySelectorAll('.cand').forEach(el => {
    const i = +el.dataset.id;
    el.style.cursor = 'default';
    if (i === st.answer) el.classList.add('right'); else if (i === id) el.classList.add('wrong');
    el.querySelector('small').textContent = `周の半分 ${X.half_perimeter(i).toFixed(2)}`;
  });
  $('msg').className = ok ? 'ok' : 'ng';
  $('msg').textContent = ok ? `正解! +${got} 点${easy ? '' : `(測定 ${n} 回${st.hint ? '・ヒントあり' : ''})`}` : `不正解。答えは「${NAMES[st.answer]}」でした。0 点`;
  explain();
  $('afterCard').hidden = false;
  $('next').textContent = st.round >= ROUNDS ? 'もう一度最初から' : '次の問題へ';
  refresh();
  $('afterCard').scrollIntoView({ behavior: 'smooth', block: 'nearest' });
}

function explain() {
  // Δ = ½∫₀^π W dθ を、この問題の W から実際に数える(1° きざみの中点)
  let delta = 0;
  for (let d = 0; d < 180; d++) delta += X.measure(d + 0.5) * Math.PI / 180;
  delta /= 2;
  const hp = X.half_perimeter(st.answer), flip = X.round_flip() ? 'あり' : 'なし';
  $('explain').textContent =
    `正解: ${NAMES[st.answer]}\n${NOTES[st.answer]}\n\n` +
    `この問題の W(緑の線)から Δ = ½∫W dθ を数えると ${delta.toFixed(3)}。` +
    `図形の周の半分は ${hp.toFixed(3)}。一致します(影の長さの平均が周を決める)。\n\n` +
    `隠れていた図形は ${X.round_rot().toFixed(0)}° 回して、裏返し${flip}、少しずらして置いてありました。` +
    `回転はグラフが横にずれるだけ、平行移動は W を変えないので、影からは当てられません。`;
  const pts = points(X.round_points());
  const cv = document.createElement('canvas'); cv.width = 120; cv.height = 80; cv.style.width = '120px'; cv.style.marginTop = '8px';
  $('explain').append(cv); drawShape(cv, pts, '#15803d', '#dcfce7');
}

// ---- 操作 ----
function measure() {
  if (st.mode !== 'hard' || st.done || st.measures.length >= MAX_MEASURES) return;
  const deg = +$('slider').value;
  if (st.measures.some(m => m.deg === deg)) return;
  st.measures.push({ deg, w: X.measure(deg) });
  refresh();
}
$('slider').addEventListener('input', refresh);
$('replay').addEventListener('click', () => { if (!st.done) startSweep(); });
document.querySelectorAll('input[name=mode]').forEach(r => r.addEventListener('change', () => {
  st.mode = r.value; st.round = 0; st.total = 0; newRound();
}));
$('measure').addEventListener('click', measure);
document.addEventListener('keydown', e => { if (e.key === 'Enter' && e.target.tagName !== 'BUTTON') { e.preventDefault(); measure(); } });
$('hint').addEventListener('click', () => {
  st.hint = true;
  $('hintMsg').textContent = `隠れた図形の Δ = ${X.half_perimeter(st.answer).toFixed(2)}(周の半分)。各候補の下の「周の半分」と見比べられます。同じ値の図形もあります。`;
  document.querySelectorAll('.cand').forEach(el => { el.querySelector('small').textContent = `周の半分 ${X.half_perimeter(+el.dataset.id).toFixed(2)}`; });
  refresh();
});
$('next').addEventListener('click', () => { if (st.round >= ROUNDS) { st.round = 0; st.total = 0; } newRound(); });

newRound();
