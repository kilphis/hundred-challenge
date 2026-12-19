// そろい札(3人で1ビット)の画面。ロジックは fuda_core.js、立方体の描画は fuda_cube.js。
import {
  PLAYERS, COLORS, initialState, withHold, deck, dims, size, ones,
  diffCells, reorder, dropCard, peekOp, makeQuiz, checkAnswer,
} from './fuda_core.js';
import { drawCube } from './fuda_cube.js';

// ---- 文言 ----
const T = {
  title: 'そろい札',
  sub: '3人で1ビット',
  lead: 'A・B・C の3人が赤か青の札を同時に出します。3人とも同じ色なら1点、1人でも違えば0点。'
      + '得点表は「Aの札 × Bの札 × Cの札」の立方体で、1点のマスは3人が共通に持つ色の数だけです。',
  s1: '1. 札を配る',
  s1help: 'チェックで誰がどの色の札を持つかを決めます。表の大きさと1点のマスは、別々に増減します。',
  size: '表の大きさ', sizeNote: '0点のマスも数える',
  ones: '1点のマス', onesNote: '3人とも同じ色のマスだけ',
  s2: '2. 手元だけの加工',
  s2help: '自分の札だけで決められる操作は、他の人の情報を使わずにできます。札を選んで試しましょう。',
  swap: '並べ替え(2枚を入れ替え)', drop: '札を捨てる',
  swapHint: '入れ替える札を2枚クリックしてください。',
  dropHint: '捨てる札をクリックしてください。',
  peek: 'Bの札を見てから決める',
  peekDesc: '手元だけでできる操作 = 自分の札を並べ替える・捨てる(他の人の情報は要らない)。'
          + 'できない操作 = 他の人の札を見てから自分の札を決める(他の人の情報を使ってしまう)。',
  reset: '最初に戻す',
  s3: '3. 出題', again: 'もう一度', next: '次へ', last: '結果を見る', answer: '答える',
  yes: '手元の情報だけでできる', no: '手元の情報だけではできない',
  qSize: '表の大きさ', qOnes: '1点のマス',
};
const N_QUESTIONS = 6;

// ---- 小道具 ----
const h = (tag, props = {}, ...kids) => {
  const e = document.createElement(tag);
  for (const [k, v] of Object.entries(props)) {
    if (k === 'class') e.className = v;
    else if (k.startsWith('on')) e.addEventListener(k.slice(2), v);
    else if (v === true) e.setAttribute(k, '');
    else if (v !== false && v != null) e.setAttribute(k, v);
  }
  for (const c of kids.flat()) if (c != null) e.append(c);
  return e;
};
const chip = (id) => h('span', { class: 'fd-chip' + (id === 2 ? ' light' : ''), style: `background:${COLORS[id].css}` }, COLORS[id].name);
const sec = (title, ...kids) => h('div', { class: 'card' }, h('h2', {}, title), ...kids);

// 立方体 canvas(幅が変わるたびに再描画できるよう _redraw を持たせる)
const cubeBox = (getState, getOpts, mini) => {
  const cv = h('canvas');
  cv._redraw = () => drawCube(cv, getState(), { maxP: mini ? 32 : 46, ...(getOpts ? getOpts() : {}) });
  return { cv, el: h('div', { class: mini ? 'fd-cubebox fd-mini' : 'fd-cubebox' }, cv) };
};

// ---- 状態(モジュール内で一つ) ----
let state = initialState();
let added = new Set(), pulse = 0, dealNote = '';
let player = 0, mode = 'swap', pick = null, handMsg = null;  // handMsg = {text, cls}
let quiz = [], qi = 0, score = 0, result = null, userAns = null;
let mainCube = null, animT = 0;

const root = document.getElementById('fudaView');
const secDeal = h('div'), secHand = h('div'), secQuiz = h('div');

function redrawAll() { root.querySelectorAll('canvas').forEach((c) => c._redraw && c._redraw()); }

function flash(keys) {
  added = new Set(keys); animT = performance.now();
  const step = (now) => {
    const t = (now - animT) / 1100;
    pulse = Math.max(0, 1 - t);
    if (mainCube) mainCube.cv._redraw();
    if (t < 1) requestAnimationFrame(step); else added = new Set();
  };
  if (keys.length) requestAnimationFrame(step); else pulse = 0;
}

// ---- 1. 札を配る ----
function describeChange(prev, next, d) {
  const parts = [];
  if (d.added.length) {
    parts.push(d.addedOnes === 0
      ? `${d.added.length} マス増えた。増えたマスは<b>すべて0点</b>。`
      : `${d.added.length} マス増えて、そのうち <b>${d.addedOnes} マスが1点</b>のマスだった。`);
  }
  if (d.removed.length) parts.push(`${d.removed.length} マス減った(1点のマス: ${ones(prev)} → ${ones(next)})。`);
  return parts.length ? parts.join(' ') : '表のマスは変わらなかった。';
}

function setHold(color, p, on) {
  const prev = state;
  state = withHold(state, color, p, on);
  const d = diffCells(prev, state);
  dealNote = describeChange(prev, state, d);
  pick = null; handMsg = null;
  flash(d.added);
  renderDeal(); renderHand();
}

function renderDeal() {
  const [a, b, c] = dims(state);
  const table = h('table', { class: 'fd-table' },
    h('tr', {}, h('th'), PLAYERS.map((p) => h('th', {}, p))),
    COLORS.map((col, ci) => h('tr', {},
      h('td', {}, chip(ci)),
      PLAYERS.map((_, pi) => h('td', {}, h('input', {
        type: 'checkbox', 'aria-label': `${PLAYERS[pi]}が${col.name}を持つ`,
        checked: state.hold[ci][pi], onchange: (e) => setHold(ci, pi, e.target.checked),
      }))))));
  mainCube = cubeBox(() => state, () => ({ added, pulse }));
  const note = h('div', { class: 'fd-note' });
  note.innerHTML = dealNote;
  const nums = h('div', { class: 'fd-nums' },
    h('div', { class: 'fd-num size' }, h('small', {}, `${T.size}(${T.sizeNote})`),
      h('b', {}, `${size(state)} マス`), h('div', { class: 'f' }, `${a} × ${b} × ${c}`)),
    h('div', { class: 'fd-num ones' }, h('small', {}, `${T.ones}(${T.onesNote})`),
      h('b', {}, `${ones(state)} 個`)));
  secDeal.replaceChildren(sec(T.s1, h('p', { class: 'fd-lead' }, T.s1help),
    h('div', { class: 'fd-split' },
      h('div', { class: 'fd-left' }, table),
      h('div', { class: 'fd-right' }, mainCube.el, nums, note))));
  mainCube.cv._redraw();
}

// ---- 2. 手元だけの加工 ----
function onCard(pos, colorId) {
  if (mode === 'drop') {
    const r = dropCard(state, player, colorId);
    if (r.ok) {
      const prev = state; state = r.state;
      const d = diffCells(prev, state);
      dealNote = describeChange(prev, state, d);
      handMsg = { text: `${r.message}\n表の大きさ ${r.before.size} → ${r.after.size} マス、1点のマス ${r.before.ones} → ${r.after.ones} 個`, cls: 'ok' };
      flash(d.added);
    } else handMsg = { text: r.message, cls: 'ng' };
    pick = null;
  } else if (pick == null) { pick = pos; handMsg = null; }
  else if (pick === pos) pick = null;
  else {
    const r = reorder(state, player, pick, pos);
    if (r.ok) state = r.state;
    handMsg = { text: r.message, cls: r.ok ? 'ok' : 'ng' };
    pick = null;
  }
  renderDeal(); renderHand();
}

function renderHand() {
  const btn = (label, on, cur) => h('button', { class: cur ? 'sel' : '', onclick: on }, label);
  const players = h('div', { class: 'fd-bar' }, h('b', {}, '見る人'),
    PLAYERS.map((p, i) => btn(p, () => { player = i; pick = null; handMsg = null; renderHand(); }, i === player)));
  const modes = h('div', { class: 'fd-bar' },
    btn(T.swap, () => { mode = 'swap'; pick = null; handMsg = null; renderHand(); }, mode === 'swap'),
    btn(T.drop, () => { mode = 'drop'; pick = null; handMsg = null; renderHand(); }, mode === 'drop'));
  const cards = deck(state, player);
  const deckEl = h('div', { class: 'fd-deck' }, cards.length ? cards.map((cid, pos) =>
    h('button', { class: 'fd-card' + (pick === pos ? ' picked' : ''), style: `background:${COLORS[cid].css};color:${cid === 2 ? '#1f2933' : '#fff'}`,
      onclick: () => onCard(pos, cid) }, COLORS[cid].name))
    : h('span', { class: 'muted' }, '札がありません'));
  const msg = h('div', { class: 'fd-msg' + (handMsg ? ' ' + handMsg.cls : '') }, handMsg ? handMsg.text : (mode === 'swap' ? T.swapHint : T.dropHint));
  const peekBox = h('div');
  const peekBtn = h('button', { onclick: () => {
    const r = peekOp();
    peekBox.replaceChildren(h('div', { class: 'fd-msg ng' }, `${r.title}\n${r.reason}`), h('div', { class: 'fd-peekdesc' }, T.peekDesc));
  } }, T.peek);
  secHand.replaceChildren(sec(T.s2, h('p', { class: 'fd-lead' }, T.s2help), players, modes,
    h('div', { class: 'muted' }, `${PLAYERS[player]} の札(左から順に)`), deckEl, msg,
    h('div', { class: 'fd-bar' }, peekBtn,
      h('button', { onclick: () => { state = initialState(); added = new Set(); dealNote = ''; pick = null; handMsg = null; renderDeal(); renderHand(); } }, T.reset)),
    peekBox));
}

// ---- 3. 出題 ----
function startQuiz() { quiz = makeQuiz(Math.random, N_QUESTIONS); qi = 0; score = 0; result = null; userAns = null; renderQuiz(); }

function submit(q, ans) {
  if (result) return;
  userAns = ans; result = checkAnswer(q, ans);
  if (result.correct) score++;
  renderQuiz();
}

function renderQuiz() {
  if (qi >= quiz.length) {
    secQuiz.replaceChildren(sec(T.s3, h('div', { class: 'fd-score' }, `${quiz.length} 問中 ${score} 問正解`),
      h('div', { class: 'fd-bar' }, h('button', { class: 'primary', onclick: startQuiz }, T.again))));
    return;
  }
  const q = quiz[qi];
  const kids = [h('div', { class: 'muted' }, `第 ${qi + 1} 問 / ${quiz.length} 問`), h('div', { class: 'fd-q' }, q.prompt)];
  if (q.type === 'count') {
    const s0 = cubeBox(() => q.setup, null, true);
    kids.push(h('div', { class: 'fd-cap' }, 'はじめの表'), s0.el, h('div', { class: 'fd-q' }, q.change));
    const iSize = h('input', { type: 'number', min: 0, value: userAns ? userAns.size : null, disabled: !!result });
    const iOnes = h('input', { type: 'number', min: 0, value: userAns ? userAns.ones : null, disabled: !!result });
    kids.push(h('div', { class: 'fd-inputs' },
      h('label', {}, T.qSize, iSize, 'マス'), h('label', {}, T.qOnes, iOnes, '個'),
      h('button', { class: 'primary', disabled: !!result, onclick: () => {
        if (iSize.value === '' || iOnes.value === '') return;
        submit(q, { size: Number(iSize.value), ones: Number(iOnes.value) });
      } }, T.answer)));
    if (result) {
      const a = cubeBox(() => q.after, null, true);
      kids.push(h('div', { class: 'fd-cap' }, `変えたあとの表(大きさ ${q.answer.size} マス、1点のマス ${q.answer.ones} 個)`), a.el);
    }
  } else if (q.type === 'choice') {
    kids.push(h('div', { class: 'fd-opts' }, q.options.map((o, i) => h('button', {
      class: result ? (i === q.correct ? 'right' : (i === userAns ? 'wrong' : '')) : '',
      disabled: !!result, onclick: () => submit(q, i) }, o))));
  } else {
    kids.push(h('div', { class: 'fd-msg' }, q.text), h('div', { class: 'fd-bar' },
      h('button', { disabled: !!result, class: result && userAns === true ? 'sel' : '', onclick: () => submit(q, true) }, T.yes),
      h('button', { disabled: !!result, class: result && userAns === false ? 'sel' : '', onclick: () => submit(q, false) }, T.no)));
  }
  if (result) {
    kids.push(h('div', { class: 'fd-msg ' + (result.correct ? 'ok' : 'ng') }, (result.correct ? '正解。 ' : '不正解。 ') + result.explain),
      h('div', { class: 'fd-bar' }, h('button', { class: 'primary', onclick: () => { qi++; result = null; userAns = null; renderQuiz(); } },
        qi + 1 >= quiz.length ? T.last : T.next)));
  }
  secQuiz.replaceChildren(sec(T.s3, kids));
  redrawAll();
}

// ---- 起動 ----
root.append(
  h('header', {}, h('h1', {}, T.title), h('span', { class: 'fd-sub' }, T.sub)),
  h('p', { class: 'muted' }, T.lead), secDeal, secHand, secQuiz);
renderDeal(); renderHand(); startQuiz();

let lastW = 0;
new ResizeObserver(() => {
  const w = root.clientWidth;
  if (w !== lastW) { lastW = w; if (w) redrawAll(); }
}).observe(root);
window.addEventListener('fudashow', redrawAll);
