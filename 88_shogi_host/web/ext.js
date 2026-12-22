// 追加機能の画面側: 名前・チャット・入玉宣言・引き分け提案・接続状況・通知・振り駒・解析グラフ・棋譜の読み込み
// app.js から呼ばれる(S, send, toast, roomId などは app.js の変数)
const STAMPS = ['よろしくお願いします', 'ありがとうございました', '待った！', 'いい手！', 'うっかり…', '考え中', 'お先にどうぞ'];
const myName = () => localStorage.getItem('shogi.name') || '';

// ---------- 名前(初めて入る友人に聞く) ----------
function extNameGate() {
  return new Promise(res => {
    if (localStorage.getItem('shogi.token.' + roomId) || localStorage.getItem('shogi.name') !== null) return res();
    app.innerHTML = `<main class="lobby"><h1>将棋ホスト</h1><form class="card" id="nf"><h2>名前を入れてください</h2>
      <p class="muted small">対局中と棋譜に表示されます(12文字まで)。空のままなら「友人」になります。</p>
      <div class="row"><input name="n" maxlength="12" autofocus placeholder="例: たろう"> <button class="primary" type="submit">入る</button></div></form></main>`;
    $('#nf').onsubmit = e => { e.preventDefault(); localStorage.setItem('shogi.name', new FormData(e.target).get('n').trim()); res(); };
  });
}
function extOnHello(m) {
  if (m.you >= 0 && myName()) send({ t: 'name', name: myName() });
}

// ---------- 接続の様子(接続中・切断中・応答時間) ----------
const fmtAway = ms => { const s = Math.floor(ms / 1000); return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; };
function extConn(c) {
  if (S.status === 'waiting' && !S.present[c] && S.away[c] == null) return '';
  if (S.present[c]) return ` ・<span class="on">● 接続中${S.rtt[c] != null ? ` ${S.rtt[c]}ms` : ''}</span>`;
  const run = S.status === 'playing' && S.clock.timed;
  return ` ・<span class="off">○ 切断中 <span data-away="${c}">${S.away[c] != null ? fmtAway(S.away[c]) : ''}</span>${run ? ' (時計停止)' : ''}</span>`;
}
function extPauseBanner() {
  if (!(S.status === 'playing' && S.clock.paused)) return '';
  const who = [0, 1].filter(c => !S.present[c]).map(c => S.names[c]).join('・');
  return `<div class="banner warn"><b>⏸ 時計を止めています</b><span>${esc(who)} の接続が切れています。つながると再開します</span></div>`;
}
function extTick() {
  document.querySelectorAll('[data-away]').forEach(el => {
    const c = +el.dataset.away;
    if (S.away[c] != null) el.textContent = fmtAway(S.away[c] + performance.now() - snapAt);
  });
}
function extStart() {
  setInterval(() => send({ t: 'ping', ts: Date.now() }), 6000);
}
function extOnPong(m) {
  const ms = Date.now() - m.ts;
  if (S && S.you >= 0 && ms >= 0 && ms < 60000) send({ t: 'rtt', ms });
}

// ---------- 通知 ----------
let blinkTimer = null;
function extBlink(msg) {
  if (!document.hidden || blinkTimer) return;
  let on = false;
  blinkTimer = setInterval(() => {
    if (!document.hidden) { clearInterval(blinkTimer); blinkTimer = null; document.title = '将棋ホスト'; return; }
    document.title = (on = !on) ? msg : '将棋ホスト';
  }, 900);
}
function extNotify(title, body) {
  if (!document.hidden) return;
  extBlink('★ ' + title);
  try { if ('Notification' in window && Notification.permission === 'granted') new Notification(title, { body, tag: 'shogi' }); } catch (e) { }
}
function chime() {
  try {
    ac = ac || new (window.AudioContext || window.webkitAudioContext)();
    const t = ac.currentTime;
    [660, 990].forEach((f, i) => {
      const o = ac.createOscillator(), g = ac.createGain();
      o.type = 'triangle'; o.frequency.value = f;
      g.gain.setValueAtTime(0.14, t + i * 0.11); g.gain.exponentialRampToValueAtTime(0.001, t + i * 0.11 + 0.25);
      o.connect(g).connect(ac.destination); o.start(t + i * 0.11); o.stop(t + i * 0.11 + 0.26);
    });
  } catch (e) { }
}

// 状態が届いたとき。prev は前の状態(最初は null)
function extOnState(prev, m) {
  const me = m.you;
  if (m.status === 'playing' && m.check && (!prev || !prev.check || prev.cursor !== m.cursor)) chime();
  if (!prev) { if (m.status === 'playing' && m.furigoma && m.cursor === 0) extFurigoma(); return; }
  if (prev.status === 'waiting' && m.status === 'playing' && m.furigoma) extFurigoma();
  if (me < 0) return;
  if (m.status === 'playing' && m.turn === me && (prev.turn !== m.turn || prev.status !== m.status)) extNotify('あなたの番です', `${m.names[1 - me]}が指しました`);
  if (m.undo >= 0 && m.undo !== me && prev.undo !== m.undo) extNotify('待ったの申し込み', `${m.names[m.undo]}が「待った」を求めています`);
  if (m.drawReq >= 0 && m.drawReq !== me && prev.drawReq !== m.drawReq) extNotify('引き分けの提案', `${m.names[m.drawReq]}が引き分けを提案しています`);
  if (prev.status !== 'over' && m.status === 'over') extNotify('対局が終わりました', m.result.reason);
  if (m.chatN > prev.chatN) {
    const last = m.chat[m.chat.length - 1];
    if (last && last[0] !== me) { beep(); extNotify(m.names[last[0]], last[1]); }
  }
}
function extFurigoma() {
  const key = 'shogi.furi.' + roomId;
  if (localStorage.getItem(key)) return;
  localStorage.setItem(key, '1');
  const fu = S.furigoma.filter(Boolean).length;
  const q = document.createElement('div'); q.className = 'ask furi';
  q.innerHTML = `<div><p>振り駒</p><div class="coins">${S.furigoma.map((f, i) => `<span class="coin ${f ? 'fu' : 'to'}" style="animation-delay:${i * .12}s">${f ? '歩' : 'と'}</span>`).join('')}</div>
    <p class="small">歩が${fu}枚・と金が${5 - fu}枚 → <b>${esc(S.names[0])}</b> が先手</p></div>`;
  document.body.appendChild(q);
  const close = () => q.remove();
  q.onclick = close; setTimeout(close, 6000);
}

// ---------- 画面の入力を作り直しても消さない ----------
function extKeep() {
  const el = document.activeElement, id = el && el.id;
  const val = id && el.value !== undefined ? el.value : null, pos = id && el.selectionStart;
  const chatVal = $('#chatIn') ? $('#chatIn').value : '';
  return () => {
    const c = $('#chatIn'); if (c && id !== 'chatIn') c.value = chatVal;
    if (id) { const n = document.getElementById(id); if (n) { if (val !== null) n.value = val; n.focus(); try { n.setSelectionRange(pos, pos); } catch (e) { } } }
    const log = $('#chatLog'); if (log) log.scrollTop = log.scrollHeight;
  };
}

// ---------- 横のパネル ----------
const cpText = cp => Math.abs(cp) > 20000 ? (cp > 0 ? '先手の詰み' : '後手の詰み') : (cp > 0 ? '+' : '') + cp;
function evalGraph() {
  const A = S.analysis, ev = A.evals, n = ev.length;
  const W = 300, H = 80, x = i => (n > 1 ? i / (n - 1) : 0) * W, y = v => H / 2 - Math.max(-1500, Math.min(1500, v)) / 1500 * (H / 2 - 4);
  const pts = ev.map((v, i) => v == null ? null : [x(i), y(v)]);
  let d = '', pen = false;
  pts.forEach(p => { if (p) { d += (pen ? 'L' : 'M') + p[0].toFixed(1) + ' ' + p[1].toFixed(1); pen = true; } else pen = false; });
  const done = ev.filter(v => v != null).length;
  return `<svg id="graph" viewBox="0 0 ${W} ${H}" class="graph"><rect width="${W}" height="${H}" fill="#fffdf8"/>
    <line x1="0" x2="${W}" y1="${H / 2}" y2="${H / 2}" stroke="#d8cbb0"/><path d="${d}" fill="none" stroke="#b5452b" stroke-width="1.6"/>
    <line x1="${x(S.cursor)}" x2="${x(S.cursor)}" y1="0" y2="${H}" stroke="#2d6cdf" stroke-width="1.2"/></svg>
    <div class="muted small">上が先手有利 ・ 解析 ${done}/${n}${done < n ? ' (計算中…)' : ''}</div>`;
}
function analysisCard() {
  const A = S.analysis;
  let h = `<div class="card"><h3>解析(内蔵エンジン)</h3><p class="muted small">2〜3手読みの弱いエンジンです。参考程度に見てください。</p>
    <button data-act="analyze">${A.on ? '解析をやめる' : '解析する'}</button>`;
  if (A.on) {
    const cur = A.evals[S.cursor];
    h += `${evalGraph()}<p>この局面: <b>${cur == null ? '計算中…' : cpText(cur)}</b></p>`;
    h += A.cands ? `<div class="cands">${A.cands.map(([t, s], i) => `<div><i>${i + 1}</i>${esc(t)}<b>${cpText(s)}</b></div>`).join('') || '(合法手なし)'}</div>` : '<p class="muted small">候補手を計算中…</p>';
  }
  return h + '</div>';
}
function chatCard() {
  const log = S.chat.map(([c, t]) => `<div class="msg c${c}${c === S.you ? ' me' : ''}"><b>${esc(S.names[c])}</b> ${esc(t)}</div>`).join('') || '<span class="muted small">まだ何もありません</span>';
  const can = S.you >= 0;
  return `<div class="card"><h3>ひとこと</h3><div class="chatlog" id="chatLog">${log}</div>
    ${can ? `<div class="stamps">${STAMPS.map(s => `<button class="chip" data-act="stamp" data-s="${esc(s)}">${esc(s)}</button>`).join('')}</div>
    <form id="chatForm" class="row"><input id="chatIn" maxlength="40" placeholder="一言(40字まで)" autocomplete="off"> <button type="submit">送る</button></form>
    <form id="nameForm" class="row small"><label class="muted">名前</label><input id="nameIn" maxlength="12" value="${esc(myName() || '')}" placeholder="${esc(S.names[S.you])}"> <button type="submit">変更</button></form>` : ''}</div>`;
}
function declCard() {
  if (!(S.status === 'playing' && S.you >= 0)) return '';
  const d = S.decl, me = S.you;
  if (!d[0].kingIn && !d[1].kingIn) return '';
  const row = c => `<div class="small">${c === 0 ? '▲先手' : '△後手'}: 玉${d[c].kingIn ? '入' : '—'} ・ 敵陣の駒 ${d[c].count}枚 ・ ${d[c].pts}点 / ${d[c].need}点</div>`;
  return `<div class="card"><h3>入玉(27点法)</h3>${row(0)}${row(1)}
    <p class="muted small">玉が敵陣で、駒10枚以上・点数が足りて王手でないとき、自分の番に宣言できます。</p>
    <button class="primary" data-act="declare" ${S.turn === me && d[me].ok ? '' : 'disabled'}>入玉宣言</button></div>`;
}
function drawCard() {
  if (!(S.status === 'playing' && S.you >= 0)) return '';
  if (S.drawReq === S.you) return `<div class="card">引き分けを提案中…</div>`;
  if (S.drawReq >= 0) return `<div class="card ask-undo"><b>${esc(S.names[S.drawReq])}が引き分け(持将棋)を提案しています</b><div><button class="primary" data-act="draw_yes">受ける</button><button data-act="draw_no">断る</button></div></div>`;
  return `<div class="ctl"><button data-act="draw_req">引き分けを提案</button></div>`;
}
function notifBtn() {
  return ('Notification' in window && Notification.permission === 'default') ? `<p class="small"><button data-act="notif">🔔 手番をデスクトップ通知する</button></p>` : '';
}
function extSide() {
  let h = extPauseBanner();
  return h;
}
function extPanels() {
  let h = declCard() + drawCard();
  if (S.status === 'over') h += analysisCard();
  h += chatCard() + notifBtn();
  if (S.saved && info.host) h += `<p class="muted small">棋譜を自動保存しました: games/${esc(S.saved)}</p>`;
  return h;
}

function extAct(a, d) {
  if (a === 'stamp') send({ t: 'chat', text: d.s });
  if (a === 'declare') send({ t: 'declare' });
  if (a === 'draw_req') send({ t: 'draw_req' });
  if (a === 'draw_yes') send({ t: 'draw_ans', ok: true });
  if (a === 'draw_no') send({ t: 'draw_ans', ok: false });
  if (a === 'analyze') send({ t: 'analyze', on: !S.analysis.on });
  if (a === 'notif') Notification.requestPermission().then(() => render());
}
function extBind() {
  const f = $('#chatForm');
  if (f) f.onsubmit = e => { e.preventDefault(); const t = $('#chatIn').value.trim(); if (t) { send({ t: 'chat', text: t }); $('#chatIn').value = ''; } };
  const n = $('#nameForm');
  if (n) n.onsubmit = e => { e.preventDefault(); const v = $('#nameIn').value.trim(); localStorage.setItem('shogi.name', v); send({ t: 'name', name: v }); toast('名前を変えました'); };
  const g = $('#graph');
  if (g) g.onclick = e => {
    const r = g.getBoundingClientRect(), n = S.analysis.evals.length;
    send({ t: 'goto', n: Math.round((e.clientX - r.left) / r.width * (n - 1)) });
  };
}

// ---------- ロビー: 棋譜の読み込みと、自動保存された棋譜 ----------
async function enterRoom(r, mine) {
  if (!r.ok) return toast(await r.text());
  const j = await r.json();
  localStorage.setItem('shogi.token.' + j.id, j.token);
  localStorage.setItem('shogi.rooms', JSON.stringify([j.id, ...mine].slice(0, 8)));
  location.href = '/?r=' + j.id;
}
async function importText(text, mine) {
  const r = await fetch('/api/import', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ text, side: 'black', name: myName() }) });
  enterRoom(r, mine);
}
async function extLobby(mine) {
  const box = document.createElement('div');
  box.innerHTML = `<div class="card"><h2>棋譜を読み込んで感想戦</h2>
    <p class="muted small">KIF 形式(平手)の棋譜を開き、友人と一緒に見返せます。Shift-JIS も読めます。</p>
    <input type="file" id="kifFile" accept=".kif,.kifu,.txt"> <div id="kifErr" class="small" style="color:var(--accent)"></div>
    <div id="savedList" class="row"></div></div>`;
  $('.lobby').appendChild(box);
  $('#kifFile').onchange = async e => {
    const buf = await e.target.files[0].arrayBuffer();
    let text; try { text = new TextDecoder('utf-8', { fatal: true }).decode(buf); } catch (_) { text = new TextDecoder('shift_jis').decode(buf); }
    const r = await fetch('/api/import', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ text, side: 'black', name: myName() }) });
    if (!r.ok) { $('#kifErr').textContent = await r.text(); return; }
    enterRoom(r, mine);
  };
  try {
    const j = await (await fetch('/api/games')).json();
    $('#savedList').innerHTML = j.files.length ? '<div class="muted small" style="width:100%">自動保存された棋譜(新しい順)</div>' + j.files.map(f => `<button class="chip" data-f="${esc(f)}">${esc(f.replace('.kif', '').replace(/^(\d{4})-(\d\d)-(\d\d)_(\d\d)(\d\d)\d\d_[a-z0-9]+_/, '$2/$3 $4:$5 '))}</button>`).join('') : '';
    document.querySelectorAll('#savedList [data-f]').forEach(b => b.onclick = async () => importText(await (await fetch('/api/game/' + encodeURIComponent(b.dataset.f))).text(), mine));
  } catch (e) { }
}
