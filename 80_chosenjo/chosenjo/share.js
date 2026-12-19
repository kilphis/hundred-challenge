// 書き置く / 上書き。localStorage の台紙(chosenjo.note.v1)をサーバーへ送る。
// ボタンは自分で DOM に差し込む(index.html の他の部分は触らない)
(() => {
  const NOTE_KEY = 'chosenjo.note.v1', MINE_KEY = 'chosenjo.mine.v1';
  const rd = (k) => { try { return JSON.parse(localStorage.getItem(k)); } catch (e) { return null; } };
  const mine = () => rd(MINE_KEY) || { last: null, ids: [] };
  const remember = (id) => {
    const m = mine(); m.last = id; if (!m.ids.includes(id)) m.ids.push(id);
    try { localStorage.setItem(MINE_KEY, JSON.stringify(m)); } catch (e) {}
  };
  const deskUrl = (id) => new URL('desk.html?id=' + encodeURIComponent(id), location.href).href;

  const css = document.createElement('style');
  css.textContent = `
  #share{display:flex;gap:8px 12px;align-items:center;flex-wrap:wrap;justify-content:center}
  #share input{width:170px;font-size:12px;padding:5px 8px}
  #share .st{font-size:12px;color:#777}
  #shareOut{position:fixed;right:16px;bottom:16px;z-index:50;max-width:min(440px,92vw);background:#fff;border:1px solid #b9b2a2;border-radius:10px;padding:10px 12px;box-shadow:0 6px 22px rgba(0,0,0,.25);font-size:13px}
  #shareOut[hidden]{display:none}
  #shareOut .u{display:flex;gap:6px;margin:6px 0}
  #shareOut .u input{flex:1;font-size:12px;user-select:text;-webkit-user-select:text}
  #shareOut .x{float:right;border:0;background:none;cursor:pointer;font-size:16px;padding:0 4px}
  #shareOut .err{color:#a33}
  `;
  document.head.appendChild(css);

  const box = document.createElement('div'); box.id = 'share';
  box.innerHTML = `<button id="shPost" title="いまの台紙を新しい書き置きとして保存する"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 6h18v12H3zM3 7l9 7 9-7"/></svg>書き置く</button>
    <span class="opt"><input type="password" id="shPw" placeholder="パスワード(上書き用・任意)" autocomplete="off" title="付けると、あとで上書きと過去の版の閲覧ができます。4文字以上">
    <button id="shPut" title="前に書き置いた1通を、いまの台紙で上書きする(新しい版として足される)">上書き</button></span>
    <a id="shWall" href="wall.html" target="_blank" rel="noopener">過去の書き置きを読む</a>
    <span class="st" id="shSt"></span>`;
  const anchor = document.querySelector('.hint');
  if (anchor && anchor.parentNode) anchor.parentNode.insertBefore(box, anchor.nextSibling); else document.body.appendChild(box);
  const out = document.createElement('div'); out.id = 'shareOut'; out.hidden = true; document.body.appendChild(out);

  const $ = (id) => document.getElementById(id);
  const say = (html) => { out.innerHTML = '<button class="x" title="閉じる">×</button>' + html; out.hidden = false; out.querySelector('.x').onclick = () => { out.hidden = true; }; };
  const err = (m) => say(`<div class="err">${m.replace(/[<&]/g, '')}</div>`);
  const showUrl = (id, label) => {
    const u = deskUrl(id);
    say(`<div>${label}</div><div class="u"><input readonly value="${u}"><button id="shCopy">コピー</button></div><a href="${u}">開いて読む</a> · <a href="wall.html" target="_blank" rel="noopener">過去の書き置きを読む</a>`);
    out.querySelector('input').onfocus = (e) => e.target.select();
    $('shCopy').onclick = async () => {
      try { await navigator.clipboard.writeText(u); $('shCopy').textContent = 'コピーした'; }
      catch (e) { out.querySelector('input').select(); document.execCommand && document.execCommand('copy'); }
    };
  };

  async function call(path, method, body, password) {
    const headers = { 'content-type': 'application/json' };
    if (password) headers['x-password'] = password;
    let r;
    try { r = await fetch(P.API + path, { method, headers, body: JSON.stringify(body) }); }
    catch (e) { throw Object.assign(new Error('サーバーなしでは書き置けません'), { noServer: true }); }
    if (!(r.headers.get('content-type') || '').includes('json')) throw Object.assign(new Error('サーバーなしでは書き置けません'), { noServer: true });
    const j = await r.json();
    if (!r.ok) throw Object.assign(new Error(j.error || 'エラー'), { status: r.status });
    return j;
  }
  const getNote = () => {
    const n = rd(NOTE_KEY);
    if (!n || !Array.isArray(n.pieces) || !n.pieces.length) throw new Error('台紙に切れ端がありません。先に貼ってください');
    return n;
  };
  const sync = () => { const m = mine(); $('shPut').disabled = !m.last; $('shPut').title = m.last ? `上書き先: ${m.last}(新しい版として足される)` : 'まだ書き置いていないので上書きできません'; };

  $('shPost').onclick = async () => {
    try {
      const pw = $('shPw').value;
      const j = await call('notes', 'POST', { note: getNote(), password: pw || undefined });
      remember(j.id); sync();
      showUrl(j.id, j.locked ? '書き置きました。パスワード付きなので、このブラウザから上書きできます。' : '書き置きました。(パスワード無しなので、あとから上書きはできません)');
    } catch (e) { err(e.message); }
  };
  $('shPut').onclick = async () => {
    try {
      const id = mine().last; if (!id) throw new Error('上書き先がありません');
      const pw = $('shPw').value || prompt('この書き置きのパスワード');
      if (!pw) return;
      const j = await call('notes/' + id, 'PUT', { note: getNote() }, pw);
      showUrl(id, `第${j.ver}版として上書きしました。`);
    } catch (e) { err(e.status === 401 ? 'パスワードが違います' : e.message); }
  };

  sync();
  // サーバーが無いか(python の静的配信など)を静かに調べる
  fetch(P.API + 'wall').then((r) => { if (!(r.headers.get('content-type') || '').includes('json')) throw 0; })
    .catch(() => { $('shPost').disabled = $('shPut').disabled = true; $('shPw').hidden = true; $('shWall').hidden = true; $('shSt').textContent = 'サーバーなしでは書き置けません'; });
})();
