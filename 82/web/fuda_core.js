// そろい札: 画面を持たない純ロジック(DOM 不使用)。
// State = { hold: boolean[5][3], order: number[3][5] }。不変として扱い、更新は新しい State を返す。

// ───── 定義(文言・色) ─────
export const PLAYERS = ['A', 'B', 'C'];
export const COLORS = [
  { id: 0, name: '赤', css: '#dc2626' },
  { id: 1, name: '青', css: '#2563eb' },
  { id: 2, name: '黄', css: '#eab308' },
  { id: 3, name: '緑', css: '#16a34a' },
  { id: 4, name: '紫', css: '#9333ea' },
];

// local 問題の文言(できる=手元の情報だけで決まる / できない=他人の札を見る)
const LOCAL_TRUE = [
  'Aが札を並べ替える',
  'Aが1度も1点にならない札を捨てる',
  'Cが持ち札を紙に書き出す',
  'Bが自分の札の色を数える',
  'Aが自分の札のうち黄だけを裏返して脇に置く',
];
const LOCAL_FALSE = [
  'Aが、Bの出した色を見てから自分の札を決める',
  'AがBとCの札の枚数を見て札を捨てる',
  'Cが、Aの持ち札と同じ色だけを残すように札を捨てる',
  'Bが、Cの札を覗いて自分の出す色を合わせる',
  'Aが、他の2人が持っていない色を調べてから自分の札を選ぶ',
];
const CHOICE_PROMPT = '1点のマスを増やすには、何が必要か。';
const CHOICE_RIGHT = '3人が出せる色を共通にする';
const CHOICE_WRONG = [
  'Aだけ札を増やす',
  '表を大きくする',
  '3人の札の枚数を同じにそろえる',
  '札を並べ替える',
  '0のマスを減らす',
];

// ───── 状態 ─────
export function initialState() {
  const hold = COLORS.map((c) => PLAYERS.map(() => c.id <= 1));
  const order = PLAYERS.map(() => COLORS.map((c) => c.id));
  return { hold, order };
}

const pIdx = (player) => (typeof player === 'number' ? player : PLAYERS.indexOf(player));

export function withHold(state, color, player, on) {
  const p = pIdx(player);
  const hold = state.hold.map((row, c) => row.map((v, q) => (c === color && q === p ? !!on : v)));
  return { hold, order: state.order.map((o) => o.slice()) };
}

export function deck(state, player) {
  const p = pIdx(player);
  return state.order[p].filter((c) => state.hold[c][p]);
}

export function dims(state) {
  return PLAYERS.map((_, p) => deck(state, p).length);
}

export function size(state) {
  return dims(state).reduce((a, b) => a * b, 1);
}

export function cells(state) {
  const [da, db, dc] = PLAYERS.map((_, p) => deck(state, p));
  const out = [];
  da.forEach((x, i) => db.forEach((y, j) => dc.forEach((z, k) => {
    out.push({ i, j, k, x, y, z, v: x === y && y === z ? 1 : 0 });
  })));
  return out;
}

export function ones(state) {
  return COLORS.filter((c) => state.hold[c.id].every(Boolean)).length;
}

export const cellKey = (c) => `${c.x}${c.y}${c.z}`;

export function diffCells(prev, next) {
  const pk = new Set(cells(prev).map(cellKey));
  const nk = new Set(cells(next).map(cellKey));
  const added = [...nk].filter((k) => !pk.has(k));
  const removed = [...pk].filter((k) => !nk.has(k));
  const addedOnes = added.filter((k) => k[0] === k[1] && k[1] === k[2]).length;
  return { added, removed, addedOnes };
}

// ───── 手元だけの加工 ─────
export function reorder(state, player, posI, posJ) {
  const p = pIdx(player);
  const d = deck(state, p);
  const okPos = (n) => Number.isInteger(n) && n >= 0 && n < d.length;
  if (p < 0 || !okPos(posI) || !okPos(posJ)) {
    return { ok: false, state, message: 'その位置には札がない。' };
  }
  const order = state.order.map((o) => o.slice());
  const a = order[p].indexOf(d[posI]);
  const b = order[p].indexOf(d[posJ]);
  [order[p][a], order[p][b]] = [order[p][b], order[p][a]];
  const next = { hold: state.hold.map((r) => r.slice()), order };
  return {
    ok: true,
    state: next,
    message: '札を並べ替えた。表の見た目は変わるが、大きさも1点のマス数も同じ。',
  };
}

export function dropCard(state, player, color) {
  const p = pIdx(player);
  const name = COLORS[color]?.name;
  if (p < 0 || !name || !state.hold[color][p]) {
    return { ok: false, state, message: `${PLAYERS[p] ?? '?'}は${name ?? '?'}を持っていない。` };
  }
  const before = { size: size(state), ones: ones(state) };
  const next = withHold(state, color, p, false);
  const after = { size: size(next), ones: ones(next) };
  const everyone = state.hold[color].every(Boolean);
  const others = state.hold[color].filter((v, q) => q !== p && v).length;
  let message;
  if (everyone) {
    message = `3人が持つ${name}を捨てたので、1点のマスが ${before.ones} から ${after.ones} に減った。表も ${before.size} から ${after.size} マスに縮んだ。`;
  } else if (others === 0) {
    message = `${name}は${PLAYERS[p]}しか持っていない色。捨てると表は ${before.size} から ${after.size} マスに縮むが、1点のマスは ${after.ones} のまま変わらない。`;
  } else {
    message = `${name}は一部の人しか持っていない色。捨てると表は ${before.size} から ${after.size} マスに縮むが、1点のマスは ${after.ones} のまま変わらない。`;
  }
  return { ok: true, state: next, message, before, after };
}

export function peekOp() {
  return {
    ok: false,
    title: 'Bの札を見てから自分の札を決める',
    reason: '手元の情報だけでは決められない。各人の操作は、自分の札だけから決まる関数(局所写像)でなければならず、他人の札を見ることはできない。',
  };
}

// ───── 出題 ─────
function shuffle(arr, rng) {
  const a = arr.slice();
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}
const pick = (arr, rng) => arr[Math.floor(rng() * arr.length)];

function describeState(state) {
  return PLAYERS.map((n, p) => `${n}は${deck(state, p).map((c) => COLORS[c].name).join('・')}`).join('、');
}

function dimsText(state) {
  const d = dims(state);
  return `${d.join('×')}=${size(state)}`;
}

// mode: one=1人だけ / two=2人 / three=3人 / multi=2色をそれぞれ別の人に
function makeCount(rng, mode, id) {
  let setup = initialState();
  if (rng() < 0.5) setup = withHold(setup, 2, 0, true); // Aだけ黄を持つ状態から始める
  const free = COLORS.filter((c) => c.id >= 2 && !setup.hold[c.id].some(Boolean)).map((c) => c.id);
  const colors = mode === 'multi' ? shuffle(free, rng).slice(0, 2) : [pick(free, rng)];
  const adds = []; // [color, [player...]]
  for (const c of colors) {
    const want = { one: 1, two: 2, three: 3, multi: 1 + Math.floor(rng() * 2) }[mode];
    const ps = shuffle([0, 1, 2], rng).slice(0, want).sort();
    adds.push([c, ps]);
  }
  let after = setup;
  for (const [c, ps] of adds) for (const p of ps) after = withHold(after, c, p, true);
  const change = adds
    .map(([c, ps]) => `${COLORS[c].name}を${ps.map((p) => PLAYERS[p]).join('と')}に足す`)
    .join('。さらに');
  return {
    id, type: 'count',
    prompt: `いま ${describeState(setup)}。ここで、${change}と、表は何マスで、1点のマスは何マスになるか。`,
    setup, change, after,
    answer: { size: size(after), ones: ones(after) },
  };
}

function makeChoice(rng, id) {
  const options = shuffle([CHOICE_RIGHT, ...shuffle(CHOICE_WRONG, rng).slice(0, 3)], rng);
  return { id, type: 'choice', prompt: CHOICE_PROMPT, options, correct: options.indexOf(CHOICE_RIGHT) };
}

function makeLocal(rng, id, used) {
  const correct = rng() < 0.5;
  const pool = (correct ? LOCAL_TRUE : LOCAL_FALSE).filter((t) => !used.has(t));
  const text = pick(pool.length ? pool : correct ? LOCAL_TRUE : LOCAL_FALSE, rng);
  used.add(text);
  return { id, type: 'local', prompt: 'この操作は、手元(自分の札)の情報だけでできるか。', text, correct };
}

export function makeQuiz(rng = Math.random, n = 6) {
  const nChoice = n >= 3 ? 1 : 0;
  const nCount = Math.min(n - nChoice, rng() < 0.5 ? 2 : 3);
  const nLocal = n - nChoice - nCount;
  const modes = shuffle(['one', 'two', 'three', 'multi'], rng);
  const qs = [];
  for (let i = 0; i < nCount; i++) qs.push(makeCount(rng, modes[i % modes.length], `q${qs.length + 1}`));
  for (let i = 0; i < nChoice; i++) qs.push(makeChoice(rng, `q${qs.length + 1}`));
  const used = new Set();
  for (let i = 0; i < nLocal; i++) qs.push(makeLocal(rng, `q${qs.length + 1}`, used));
  return qs;
}

export function checkAnswer(q, ans) {
  if (q.type === 'count') {
    const { size: s, ones: o } = q.answer;
    const correct = !!ans && ans.size === s && ans.ones === o;
    const [a, b, c] = dims(q.after);
    return {
      correct,
      explain: `表は ${dimsText(q.after)} マス(${a}枚×${b}枚×${c}枚。0のマスも数える)。1点になるのは3人が共通に持つ色の数だけで、${o}マス。表の大きさと0でないマスの数は別の量。`,
    };
  }
  if (q.type === 'choice') {
    return {
      correct: ans === q.correct,
      explain: '1点になるのは、3人が同じ色を出せるマスだけ。札や表を増やしても、共通の色が増えなければ0のマスが増えるだけ。',
    };
  }
  return {
    correct: ans === q.correct,
    explain: q.correct
      ? '自分の札だけから決まる加工(局所写像)なので、手元の情報だけでできる。'
      : '他の人の札や出した色を見る必要があり、自分の札だけの関数ではない。手元の情報だけではできない。',
  };
}
