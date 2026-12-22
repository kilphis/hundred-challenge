// 描画の部品: 駒(SVG)・盤・持ち駒・時計の表記
const KJ = { P: '歩', L: '香', N: '桂', S: '銀', G: '金', B: '角', R: '飛', '+P': 'と', '+L': '杏', '+N': '圭', '+S': '全', '+B': '馬', '+R': '龍' };
const HAND_KINDS = ['P', 'L', 'N', 'S', 'G', 'B', 'R']; // 持ち駒の添字 = 種類
const HAND_SHOW = [6, 5, 4, 3, 2, 1, 0];               // 表示順(飛・角・金…)
const FILE_ZEN = ['９', '８', '７', '６', '５', '４', '３', '２', '１'];
const RANK_KAN = ['一', '二', '三', '四', '五', '六', '七', '八', '九'];

function pieceSVG(c, kind, rot) {
  const ch = kind === 'K' ? (c === 0 ? '王' : '玉') : KJ[kind];
  const red = kind[0] === '+' ? ' red' : '';
  return `<svg class="pc${rot ? ' rot' : ''}${red}" viewBox="0 0 40 44"><polygon points="20,2 35,9 38,42 2,42 5,9"/><text x="20" y="32" text-anchor="middle">${ch}</text></svg>`;
}

// state: サーバーからの状態。flip: 後手側から見るか。sel: 選択中。dests: 行き先のマス番号の集合
function boardHTML(S, flip, sel, dests) {
  let h = '';
  const checkSq = S.check ? S.board.findIndex(p => p && p[0] === S.turn && p[1] === 'K') : -1;
  for (let r = 0; r < 9; r++) {
    for (let col = 0; col < 9; col++) {
      const x = flip ? 8 - col : col, y = flip ? 8 - r : r, sq = y * 9 + x;
      const p = S.board[sq];
      const cls = ['cell'];
      if (S.last && (S.last[1] === sq || S.last[0] === sq)) cls.push('last');
      if (sq === checkSq) cls.push('check');
      if (sel && sel.from === sq) cls.push('sel');
      if (dests.has(sq)) cls.push(p ? 'cap' : 'dest');
      const rot = p && ((p[0] === 1) !== flip);
      h += `<div class="${cls.join(' ')}" data-sq="${sq}">${p ? pieceSVG(p[0], p[1], rot) : ''}</div>`;
    }
  }
  return h;
}

function coordsHTML(flip) {
  const files = [...Array(9).keys()].map(i => `<span>${FILE_ZEN[flip ? 8 - i : i]}</span>`).join('');
  const ranks = [...Array(9).keys()].map(i => `<span>${RANK_KAN[flip ? 8 - i : i]}</span>`).join('');
  return { files, ranks };
}

function handHTML(S, c, rot, sel, canPick) {
  let h = '';
  for (const k of HAND_SHOW) {
    const n = S.hand[c][k];
    if (!n) continue;
    const on = sel && sel.drop === k && S.turn === c;
    h += `<button class="hp${on ? ' sel' : ''}" data-hand="${k}" data-c="${c}" ${canPick && S.turn === c ? '' : 'disabled'}>${pieceSVG(c, HAND_KINDS[k], rot)}${n > 1 ? `<b>${n}</b>` : ''}</button>`;
  }
  return h || '<span class="muted">持ち駒なし</span>';
}

const fmt = ms => { const s = Math.ceil(Math.max(0, ms) / 1000); return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; };

// 時計の表示。snapAt はサーバーの状態を受け取った時刻(performance.now())
function clockView(S, c, snapAt) {
  const k = S.clock;
  if (!k.timed) return { txt: '無制限', byo: false, low: false };
  let main = k.main[c], byo = k.byo[c];
  if (k.running === c) {
    const e = performance.now() - snapAt;
    if (main > 0) { if (e <= main) main -= e; else { byo -= e - main; main = 0; } } else byo -= e;
  }
  byo = Math.max(0, byo);
  if (main > 0) return { txt: fmt(main) + (k.byoTotal ? `<small> +${k.byoTotal / 1000}秒</small>` : ''), byo: false, low: main < 30000 && !k.byoTotal };
  return { txt: fmt(byo), byo: true, low: byo <= 10000 };
}

// 駒音(WebAudio。ファイルは使わず、短い雑音+低い音で合成)
let ac = null;
function clack() {
  try {
    ac = ac || new (window.AudioContext || window.webkitAudioContext)();
    const t = ac.currentTime, n = ac.sampleRate * 0.07;
    const buf = ac.createBuffer(1, n, ac.sampleRate), d = buf.getChannelData(0);
    for (let i = 0; i < n; i++) d[i] = (Math.random() * 2 - 1) * Math.exp(-i / (n * 0.12));
    const src = ac.createBufferSource(); src.buffer = buf;
    const f = ac.createBiquadFilter(); f.type = 'bandpass'; f.frequency.value = 1400; f.Q.value = 0.8;
    const g = ac.createGain(); g.gain.value = 0.9;
    src.connect(f).connect(g).connect(ac.destination); src.start(t);
    const o = ac.createOscillator(), og = ac.createGain();
    o.frequency.setValueAtTime(220, t); o.frequency.exponentialRampToValueAtTime(90, t + 0.08);
    og.gain.setValueAtTime(0.35, t); og.gain.exponentialRampToValueAtTime(0.001, t + 0.1);
    o.connect(og).connect(ac.destination); o.start(t); o.stop(t + 0.1);
  } catch (e) { /* 音が出なくても対局には影響しない */ }
}
function beep() {
  try {
    ac = ac || new (window.AudioContext || window.webkitAudioContext)();
    const o = ac.createOscillator(), g = ac.createGain(), t = ac.currentTime;
    o.frequency.value = 880; g.gain.setValueAtTime(0.12, t); g.gain.exponentialRampToValueAtTime(0.001, t + 0.12);
    o.connect(g).connect(ac.destination); o.start(t); o.stop(t + 0.13);
  } catch (e) { }
}
