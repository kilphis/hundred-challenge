// 将棋ホスト: ロビー(ホストが対局を作る)と対局画面
const $ = s => document.querySelector(s);
const app = $('#app');
const roomId = new URLSearchParams(location.search).get('r');
{ // 復元した部屋のホスト用リンク(?r=…&t=席のトークン)。トークンをこのブラウザに保存して、URL からは消す
  const t = new URLSearchParams(location.search).get('t');
  if (roomId && t) { localStorage.setItem('shogi.token.' + roomId, t); history.replaceState(null, '', '/?r=' + roomId); }
}
const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
function toast(msg) { const t = $('#toast'); t.textContent = msg; t.hidden = false; clearTimeout(toast.h); toast.h = setTimeout(() => t.hidden = true, 2600); }
async function copy(text) { try { await navigator.clipboard.writeText(text); toast('コピーしました'); } catch (e) { toast(text); } }

// ---------------- ロビー ----------------
async function lobby() {
  const info = await (await fetch('/api/info')).json();
  if (!info.host) {
    app.innerHTML = `<main class="lobby"><h1>将棋ホスト</h1><p>ホストから届いた招待 URL(<code>…/?r=○○○</code>)を開いてください。</p></main>`;
    return;
  }
  const mine = JSON.parse(localStorage.getItem('shogi.rooms') || '[]');
  app.innerHTML = `<main class="lobby"><h1>将棋ホスト</h1>
  <p class="muted">あなたがホストです。対局を作ると、友人に送る招待 URL が出ます。</p>
  <form id="f" class="card">
    <h2>対局を作る</h2>
    <div class="row"><label>あなたの名前</label><input name="myname" maxlength="12" value="${esc(localStorage.getItem('shogi.name') || '')}" placeholder="ホスト"></div>
    <div class="row"><label>あなたの手番</label>
      <label class="chip"><input type="radio" name="side" value="black" checked>先手</label>
      <label class="chip"><input type="radio" name="side" value="white">後手</label>
      <label class="chip"><input type="radio" name="side" value="random">ランダム</label>
      <label class="chip"><input type="radio" name="side" value="furigoma">振り駒</label></div>
    <div class="row"><label>持ち時間</label>
      <select name="main"><option value="0">なし</option><option>1</option><option selected>5</option><option>10</option><option>15</option><option>30</option><option>60</option></select> 分</div>
    <div class="row"><label>秒読み</label>
      <select name="byo"><option value="0">なし</option><option>10</option><option selected>30</option><option>60</option></select> 秒</div>
    <p class="muted small">持ち時間・秒読みがどちらも「なし」なら、時計なしで指せます。</p>
    <button class="primary" type="submit">対局を作る</button>
  </form>
  ${mine.length ? `<div class="card"><h2>作った部屋</h2>${mine.map(id => `<a class="chip" href="/?r=${id}">${id}</a>`).join(' ')}</div>` : ''}</main>`;
  $('#f').onsubmit = async e => {
    e.preventDefault();
    const f = new FormData(e.target);
    const r = await fetch('/api/rooms', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ side: f.get('side'), main_min: +f.get('main'), byo_sec: +f.get('byo'), name: f.get('myname').trim() }) });
    localStorage.setItem('shogi.name', f.get('myname').trim());
    if (!r.ok) return toast(await r.text());
    const j = await r.json();
    localStorage.setItem('shogi.token.' + j.id, j.token);
    localStorage.setItem('shogi.rooms', JSON.stringify([j.id, ...mine].slice(0, 8)));
    location.href = '/?r=' + j.id;
  };
  extLobby(mine);
}

// ---------------- 対局 ----------------
let S = null, ws = null, snapAt = 0, sel = null, info = null, lastLen = -1, retry = 0;

async function game() {
  info = await (await fetch('/api/info')).json();
  if (!(await (await fetch('/api/room/' + roomId)).json()).ok) {
    app.innerHTML = `<main class="lobby"><h1>部屋が見つかりません</h1><p>ホストが終了したか、URL が違います。</p><a href="/">ロビーへ</a></main>`;
    return;
  }
  await extNameGate();
  connect();
  extStart();
  setInterval(tickClock, 200);
  document.addEventListener('keydown', e => {
    if (!S || S.status !== 'over') return;
    if (e.key === 'ArrowLeft') send({ t: 'goto', n: S.cursor - 1 });
    if (e.key === 'ArrowRight') send({ t: 'goto', n: S.cursor + 1 });
  });
  setInterval(() => send({ t: 'ping' }), 25000);
  document.addEventListener('visibilitychange', () => { if (!document.hidden) { document.title = '将棋ホスト'; if (ws && ws.readyState > 1) connect(); } });
}

function connect() {
  const tok = localStorage.getItem('shogi.token.' + roomId);
  ws = new WebSocket(`${location.protocol === 'https:' ? 'wss' : 'ws'}://${location.host}/ws/${roomId}${tok ? '?token=' + tok : ''}`);
  ws.onmessage = e => {
    const m = JSON.parse(e.data);
    retry = 0;
    if (m.t === 'hello' && m.token) localStorage.setItem('shogi.token.' + roomId, m.token);
    if (m.t === 'hello') extOnHello(m);
    if (m.t === 'pong') extOnPong(m);
    if (m.t === 'notice') toast(m.msg);
    if (m.t === 'state') onState(m);
  };
  ws.onclose = () => { toast('接続が切れました。つなぎ直しています…'); setTimeout(connect, Math.min(1000 * ++retry, 5000)); };
}
const send = o => { if (ws && ws.readyState === 1) ws.send(JSON.stringify(o)); };

function onState(m) {
  const prev = S, prevTurn = S && S.turn, prevStatus = S && S.status;
  S = m; snapAt = performance.now();
  if (lastLen >= 0 && (m.cursor !== lastLen)) clack();
  lastLen = m.cursor;
  sel = null;
  if (m.status === 'playing' && m.turn === m.you && (prevTurn !== m.turn || prevStatus !== m.status) && document.hidden) document.title = '★あなたの番';
  render();
  extOnState(prev, m);
}

const movable = () => S.you >= 0 && (S.status === 'playing' ? S.turn === S.you : S.status === 'over');
const destSet = () => {
  if (!sel) return new Set();
  return new Set(S.legal.filter(m => sel.from !== undefined ? m[0] === sel.from : (m[0] === -1 && m[3] === sel.drop)).map(m => m[1]));
};

function render() {
  const flip = S.you === 1, bottom = flip ? 1 : 0, top = 1 - bottom;
  const dests = destSet();
  const co = coordsHTML(flip);
  const restore = extKeep();
  const side = c => (c === 0 ? '先手' : '後手');
  const panel = c => `<div class="player${S.status === 'playing' && S.turn === c ? ' turn' : ''}${S.present[c] ? '' : ' away'}">
      <span class="mark">${c === 0 ? '▲' : '△'}</span><span class="pname">${esc(S.names[c])}${S.you === c ? '(あなた)' : ''}</span>
      <span class="muted small">${side(c)}${extConn(c)}</span><span class="clock" data-clock="${c}"></span></div>`;
  app.innerHTML = `<div class="game">
    <section class="boardcol">
      <div class="strip">${panel(top)}<div class="hand" id="handTop">${handHTML(S, top, true, sel, movable())}</div></div>
      <div class="boardwrap"><div class="files">${co.files}</div><div class="board" id="board">${boardHTML(S, flip, sel, dests)}</div><div class="ranks">${co.ranks}</div></div>
      <div class="strip">${panel(bottom)}<div class="hand" id="handBot">${handHTML(S, bottom, false, sel, movable())}</div></div>
    </section>
    <aside class="side">${banner()}${sidePanel()}</aside></div>`;
  tickClock();
  $('#board').onclick = onBoardClick;
  document.querySelectorAll('.hp').forEach(b => b.onclick = () => { const d = +b.dataset.hand; sel = sel && sel.drop === d ? null : { drop: d }; render(); });
  document.querySelectorAll('[data-act]').forEach(b => b.onclick = () => act(b.dataset.act, b.dataset));
  extBind(); restore();
  const kl = $('#kifu'); if (kl) { const cur = kl.querySelector('.cur'); if (cur) cur.scrollIntoView({ block: 'nearest' }); }
}

function onBoardClick(e) {
  const cell = e.target.closest('[data-sq]');
  if (!cell || !movable()) return;
  const sq = +cell.dataset.sq, p = S.board[sq];
  const dests = destSet();
  if (sel && dests.has(sq)) return perform(sq);
  if (p && p[0] === S.turn && S.legal.some(m => m[0] === sq)) { sel = sel && sel.from === sq ? null : { from: sq }; }
  else sel = null;
  render();
}

function perform(to) {
  const ms = S.legal.filter(m => m[1] === to && (sel.from !== undefined ? m[0] === sel.from : (m[0] === -1 && m[3] === sel.drop)));
  const go = m => { send({ t: 'move', f: m[0], to: m[1], k: m[3], p: !!m[2] }); sel = null; };
  if (ms.length === 2) {
    const q = document.createElement('div'); q.className = 'ask';
    q.innerHTML = '<div><p>成りますか？</p><button class="primary" id="y">成る</button><button id="n">成らない</button></div>';
    document.body.appendChild(q);
    q.querySelector('#y').onclick = () => { q.remove(); go(ms.find(m => m[2])); };
    q.querySelector('#n').onclick = () => { q.remove(); go(ms.find(m => !m[2])); };
    q.onclick = e => { if (e.target === q) { q.remove(); sel = null; render(); } };
  } else go(ms[0]);
}

function act(a, d) {
  if (a === 'resign' && confirm('投了しますか？')) send({ t: 'resign' });
  if (a === 'undo') send({ t: 'undo_req' });
  if (a === 'yes') send({ t: 'undo_ans', ok: true });
  if (a === 'no') send({ t: 'undo_ans', ok: false });
  if (a === 'goto') send({ t: 'goto', n: +d.n });
  if (a === 'again') send({ t: 'again' });
  if (a === 'go') send({ t: 'go' });
  if (a === 'copy') copy(d.u);
  extAct(a, d);
}

function banner() {
  const pb = extSide();
  return pb + banner0();
}
function banner0() {
  if (S.status === 'over') {
    const r = S.result, w = r.winner;
    const who = w < 0 ? '引き分け' : `${S.names[w]}(${w === 0 ? '先手' : '後手'})の勝ち`;
    const me = S.you < 0 ? '' : w < 0 ? '' : (w === S.you ? 'あなたの勝ち！ ' : 'あなたの負け ');
    return `<div class="banner over"><b>${me}${who}</b><span>${r.reason}</span></div>`;
  }
  if (S.status === 'playing' && S.check) return `<div class="banner warn"><b>王手</b></div>`;
  if (S.status === 'playing' && S.you >= 0) return `<div class="banner">${S.turn === S.you ? '<b>あなたの番です</b>' : '相手の番です'}</div>`;
  return '';
}

function inviteHTML() {
  const base = [['インターネット(どこからでも・学内 Wi-Fi でも可)', info.public], ['同じ Wi-Fi(学内 Wi-Fi では使えないことがあります)', info.lan]].filter(x => x[1]);
  if (!base.length) return `<p class="muted">この起動は自分のPCだけです。友人を呼ぶには <code>./run.sh</code> で起動し直してください。</p>`;
  return base.map(([n, u]) => { const url = `${u}/?r=${roomId}`; return `<div class="invite"><div><b>${n}</b><div class="url">${esc(url)}</div>
    <button data-act="copy" data-u="${esc(url)}">コピー</button></div><img src="/api/qr?u=${encodeURIComponent(url)}" alt="QR"></div>`; }).join('');
}

function sidePanel() {
  let h = '';
  if (S.status === 'waiting' && S.hold && S.seated) {
    const mover = S.names[S.turn];
    h += `<div class="card"><h3>二人そろいました</h3><p>${S.you >= 0 && info.host ? `準備ができたら始めてください。<b>押した瞬間に ${esc(mover)} の時計が動きます。</b>` : 'ホストが始めるのを待っています…'}</p>
      ${S.you >= 0 && info.host ? '<button class="primary" data-act="go">対局を始める</button>' : ''}</div>`;
  } else if (S.status === 'waiting') {
    h += `<div class="card"><h3>友人を待っています</h3>${info.host ? inviteHTML() : '<p>相手がそろうのを待っています…</p>'}<p class="muted small">持ち時間: ${S.label}</p></div>`;
  }
  if (S.status === 'playing' && S.you >= 0) {
    if (S.undo === S.you) h += `<div class="card">待ったを申し込み中…</div>`;
    else if (S.undo >= 0) h += `<div class="card ask-undo"><b>${esc(S.names[S.undo])}が「待った」を求めています</b><div><button class="primary" data-act="yes">いいよ</button><button data-act="no">だめ</button></div></div>`;
    h += `<div class="ctl"><button data-act="undo" ${S.undo >= 0 || S.cursor < 1 ? 'disabled' : ''}>待った</button><button data-act="resign" class="danger">投了</button></div>`;
  }
  if (S.status === 'over') {
    const n = S.kifu.length, c = S.cursor;
    h += `<div class="card"><h3>感想戦</h3><div class="nav">
      <button data-act="goto" data-n="0" title="最初">⏮</button><button data-act="goto" data-n="${c - 1}">◀</button>
      <span>${c} / ${n}</span><button data-act="goto" data-n="${c + 1}">▶</button><button data-act="goto" data-n="${n}">⏭</button></div>
      <p class="muted small">${S.you >= 0 ? '駒を動かして変化を試せます(2人とも操作できます)。←→キーでも進めます。' : '観戦中'}</p>
      <div class="ctl"><a class="btn" href="/api/kif/${roomId}">棋譜を保存(KIF)</a>
      ${S.you >= 0 ? `<button class="primary" data-act="again" ${S.again[S.you] ? 'disabled' : ''}>${S.again[S.you] ? '相手を待っています' : 'もう一局(先後交代)'}</button>` : ''}</div>
      ${S.you >= 0 && S.again[1 - S.you] && !S.again[S.you] ? '<p class="small">相手がもう一局を望んでいます</p>' : ''}</div>`;
  }
  h += `<div class="card kifu" id="kifu"><h3>棋譜</h3>${S.kifu.map((t, i) => `<div class="mv${i + 1 === S.cursor ? ' cur' : ''}" ${S.status === 'over' ? `data-act="goto" data-n="${i + 1}"` : ''}><i>${i + 1}</i>${esc(t)}</div>`).join('') || '<p class="muted small">まだ指していません</p>'}</div>`;
  h += extPanels();
  if (S.watchers) h += `<p class="muted small">観戦 ${S.watchers} 人</p>`;
  return h;
}

let lastBeep = -1;
function tickClock() {
  if (!S) return;
  extTick();
  document.querySelectorAll('[data-clock]').forEach(el => {
    const c = +el.dataset.clock, v = clockView(S, c, snapAt);
    el.innerHTML = v.txt; el.className = 'clock' + (v.byo ? ' byo' : '') + (v.low ? ' low' : '');
    if (v.low && v.byo && S.you === c && S.turn === c && S.status === 'playing') {
      const sec = parseInt(v.txt.split(':')[1], 10);
      if (sec <= 5 && sec !== lastBeep) { lastBeep = sec; beep(); }
    }
  });
}

if (roomId) game(); else lobby();
