// そろい札: 立方体の表(a×b×c)を canvas に斜投影で描く。
// Cの札ごとの層を横に並べる。各層は a×b の表(列=A、行=B)。幅に入らなければ折り返す。
import { COLORS, dims, cells, cellKey } from './fuda_core.js';

const S_MAX = 28;      // マス1辺の上限(px)
const PITCH = 1.14;    // マス間隔 / マス1辺
const LM = 22, HEAD = 24, FOOT = 20, GAP = 20;  // 左の目盛り・層の見出し・下の目盛り・層の間隔
const EMPTY_FILL = '#eceff3';
const EMPTY_LINE = '#cfd6df';
const ADDED_COLOR = '#f59e0b';
const INK = '#1f2933';

function dot(g, x, y, r, colorId) {
  g.beginPath();
  g.arc(x, y, r, 0, Math.PI * 2);
  g.fillStyle = COLORS[colorId].css;
  g.fill();
  g.lineWidth = 1;
  g.strokeStyle = 'rgba(0,0,0,.35)';
  g.stroke();
}

// opts: { added: Set<key>, pulse: 0..1, maxP: 小さい表(縮小描画)のとき 40 未満 }
export function drawCube(canvas, state, opts = {}) {
  const { added = new Set(), pulse = 0, maxP = 46 } = opts;
  const W = canvas.clientWidth;
  if (!W) return;
  const dpr = window.devicePixelRatio || 1;
  const [a, b, c] = dims(state);
  const mini = maxP < 40;

  // マスの大きさ s と、1段に並べる層の数 per を決める
  const layerW = (s) => LM + a * s * PITCH;
  const perRow = (s) => Math.max(1, Math.floor((W + GAP) / (layerW(s) + GAP)));
  let s = S_MAX, H = 90;
  if (a * b * c > 0) {
    const sMin = mini ? 12 : 10;
    if (mini) { while (s > sMin && perRow(s) < c) s -= 1; }
    else { while (s > sMin && layerW(s) > W) s -= 1; }
    const rows = Math.ceil(c / Math.min(perRow(s), c));
    const layerH = HEAD + b * s * PITCH + FOOT;
    H = Math.ceil(rows * layerH + (rows - 1) * GAP + 4);
  }
  canvas.style.height = H + 'px';
  canvas.width = Math.round(W * dpr);
  canvas.height = Math.round(H * dpr);
  const g = canvas.getContext('2d');
  g.setTransform(dpr, 0, 0, dpr, 0, 0);
  g.clearRect(0, 0, W, H);

  if (a * b * c === 0) {
    g.fillStyle = '#667085';
    g.font = '14px system-ui, sans-serif';
    g.textAlign = 'center';
    g.fillText('札を持たない人がいるので、表のマスは 0 個です', W / 2, H / 2);
    return;
  }

  const p = s * PITCH;
  const per = Math.min(perRow(s), c);
  const layerH = HEAD + b * p + FOOT;
  const r = Math.max(4, Math.min(7, s * 0.26));
  const list = cells(state);
  const A = [], B = [], C = [];
  for (const cell of list) {
    if (cell.j === 0 && cell.k === 0) A[cell.i] = cell.x;
    if (cell.i === 0 && cell.k === 0) B[cell.j] = cell.y;
    if (cell.i === 0 && cell.j === 0) C[cell.k] = cell.z;
  }
  g.font = 'bold 12px system-ui, sans-serif';

  for (let k = 0; k < c; k++) {
    const rowN = Math.floor(k / per), colN = k % per;
    const inRow = Math.min(per, c - rowN * per);
    const rowW = inRow * layerW(s) + (inRow - 1) * GAP;
    const ox = (W - rowW) / 2 + colN * (layerW(s) + GAP);
    const oy = 2 + rowN * (layerH + GAP);
    const x0 = ox + LM, y0 = oy + HEAD;

    // 見出し(C: 色の丸)と軸の文字
    g.fillStyle = INK; g.textAlign = 'right';
    g.fillText('C', x0 + a * p / 2 - r - 3, oy + 14);
    dot(g, x0 + a * p / 2 + 2, oy + 11, r + 1, C[k]);
    g.textAlign = 'center';
    g.fillText('B', ox + LM / 2, oy + 14);
    g.fillText('A', ox + LM / 2, y0 + b * p + 14);

    for (const cell of list) {
      if (cell.k !== k) continue;
      const x = x0 + cell.i * p, y = y0 + cell.j * p;
      g.save();
      if (cell.v === 1) {
        g.shadowColor = COLORS[cell.x].css; g.shadowBlur = 12;
        g.fillStyle = COLORS[cell.x].css;
        g.fillRect(x, y, s, s);
        g.shadowBlur = 0;
        g.lineWidth = 3; g.strokeStyle = INK;
        g.strokeRect(x, y, s, s);
      } else {
        g.fillStyle = EMPTY_FILL; g.fillRect(x, y, s, s);
        g.lineWidth = 1; g.strokeStyle = EMPTY_LINE;
        g.strokeRect(x + .5, y + .5, s - 1, s - 1);
      }
      if (pulse > 0 && added.has(cellKey(cell))) {
        g.fillStyle = `rgba(245,158,11,${0.35 * pulse})`;
        g.fillRect(x, y, s, s);
        g.globalAlpha = 0.4 + 0.6 * pulse;
        g.lineWidth = 3; g.strokeStyle = ADDED_COLOR;
        g.strokeRect(x - 1, y - 1, s + 2, s + 2);
      }
      g.restore();
    }
    // 目盛り: 列=A の色、行=B の色
    A.forEach((col, i) => dot(g, x0 + i * p + s / 2, y0 + b * p + 8, r, col));
    B.forEach((col, j) => dot(g, ox + LM - 9, y0 + j * p + s / 2, r, col));
  }
}
