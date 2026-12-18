// 読む側ページの共通部品(API 呼び出し・上部リンク・カード描画)
const Reader = (() => {
  const LINKS = [['read.html', '1通を読む'], ['wall.html', '壁'], ['random.html', 'ランダム'], ['desk.html', '机で読む'], ['index.html', '作る']];
  function nav(here) {
    const n = document.createElement('nav'); n.className = 'top';
    n.innerHTML = '<b>切り貼り予告状</b>' + LINKS.map(([h, t]) =>
      `<a href="${h === 'read.html' ? '#' : h}" data-h="${h}"${h === here ? ' class="here"' : ''}>${t}</a>`).join('');
    document.body.prepend(n);
    // 「1通を読む」は、いま読んでいる id があればそこへ。無ければ壁に出ている最新の1通へ
    const a = n.querySelector('[data-h="read.html"]');
    const id = new URLSearchParams(location.search).get('id');
    a.href = id ? 'read.html?id=' + encodeURIComponent(id) : 'random.html';
    if (!id) a.title = 'id が指定されていないので、ランダムの1通へ';
    setId(id);
  }
  // 「机で読む」は、いま見ている id があれば desk.html?id=… へ(random.html は引いたあとに呼ぶ)。無ければ手元の保存か見本
  function setId(id) {
    const d = document.querySelector('nav.top [data-h="desk.html"]');
    if (d) d.href = id ? 'desk.html?id=' + encodeURIComponent(id) : 'desk.html';
  }
  async function api(path, opt = {}) {
    const headers = { ...(opt.headers || {}) };
    if (opt.password) headers['x-password'] = opt.password;
    if (opt.body) headers['content-type'] = 'application/json';
    const r = await fetch('/api/' + path, { method: opt.method || 'GET', headers, body: opt.body ? JSON.stringify(opt.body) : undefined });
    const ct = r.headers.get('content-type') || '';
    if (!ct.includes('json')) throw Object.assign(new Error('サーバーなしでは読めません(wrangler dev で起動してください)'), { noServer: true });
    const j = await r.json();
    if (!r.ok) throw Object.assign(new Error(j.error || 'エラー'), { status: r.status });
    return j;
  }
  // el に台紙を描く。view.js(View.render)が無ければ理由を出す
  function draw(el, note) {
    el.innerHTML = '';
    if (typeof View === 'undefined') { el.style.color = '#fff'; el.style.padding = '12px'; el.textContent = 'view.js が読み込めません'; return; }
    View.render(el, note);
  }
  function card(note) { const d = document.createElement('div'); d.className = 'card'; draw(d, note); return d; }
  const fmt = (t) => new Date(t).toLocaleString('ja-JP', { hour12: false });
  return { nav, setId, api, draw, card, fmt };
})();
