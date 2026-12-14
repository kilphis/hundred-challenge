// 設定ページ: ゲートの見た目を選ぶ。
// 見本は gate.html の .page を写し(ゲートと同じ HTML・同じ CSS)、中身だけ決まった文言で埋める。
// 選ぶと GateTheme.save(theme.js)が storage.local に書く。開いているゲートは storage.onChanged で読み直す。
(async () => {
  const $ = (id) => document.getElementById(id);
  const T = window.GateTheme;
  const S = { scene: 'wait', face: 'jito', theme: T.mirror() || 'a' };
  const SAMPLE = { purpose: '返信を1件だけ', note: 'できた。ただ、途中で別のスレを開いた。次は先に目的を絞る' };

  const html = await (await fetch('gate.html')).text();
  const tpl = new DOMParser().parseFromString(html, 'text/html').getElementById('page');

  // storage.local が本物。写し(localStorage)と違えばそちらに合わせる
  if (typeof chrome !== 'undefined' && chrome.storage) {
    chrome.storage.local.get('theme', (r) => {
      if (r && T.THEMES.some((t) => t.id === r.theme) && r.theme !== S.theme) { S.theme = r.theme; mark(); }
    });
  }

  // 1枚ぶんの見本。id で中身を埋めてから id を外す(同じページに4つ並べるため)
  function preview(themeId) {
    const p = tpl.cloneNode(true);
    const q = (id) => p.querySelector('#' + id);
    const show = (id, on) => { q(id).hidden = !on; };
    p.dataset.theme = themeId;
    show('form', S.scene === 'wait'); show('open', false);
    show('shut', S.scene === 'shut'); show('review', S.scene === 'shut');
    q('line').textContent = S.scene === 'wait' ? '……また来たんですか。' : '……お疲れ様でした。';
    q('purpose').value = SAMPLE.purpose;
    q('choices').replaceChildren(...[5, 10, 15, 30].map((m) => {
      const b = document.createElement('button');
      b.type = 'button'; b.textContent = m + '分'; b.className = m === 10 ? 'pick on' : 'pick';
      return b;
    }));
    q('enter').disabled = false;
    q('shut-left').textContent = 'あと 28 分';
    q('review-title').textContent = `目的「${SAMPLE.purpose}」は達成できましたか?`;
    q('reflection').value = SAMPLE.note;
    q('review-status').textContent = '保存しました 10:32';
    q('target').textContent = '';
    p.querySelectorAll('[id]').forEach((e) => e.removeAttribute('id'));
    p.querySelectorAll('[for]').forEach((e) => e.removeAttribute('for'));
    p.querySelectorAll('input,textarea,button,a').forEach((e) => { e.tabIndex = -1; });
    return p;
  }

  function drawGirl2(page) {
    const cv = page.querySelector('canvas');
    const css = getComputedStyle(cv);
    const src = DP.toCanvas(drawGirl('white', 'cardigan', S.face, css.getPropertyValue('--girl-pose').trim() || 'stand'));
    const scale = parseInt(css.getPropertyValue('--girl-scale'), 10) || 4;
    cv.width = src.width * scale; cv.height = src.height * scale;
    const g = cv.getContext('2d'); g.imageSmoothingEnabled = false; g.drawImage(src, 0, 0, cv.width, cv.height);
  }

  function fit() {
    document.querySelectorAll('.opt .view').forEach((v) => {
      const z = v.clientWidth / 880;
      v.style.height = Math.round(540 * z) + 'px';
      v.firstChild.style.zoom = z;
    });
  }

  function pick(id) {
    S.theme = id;
    T.save(id);
    mark();
    const t = T.THEMES.find((x) => x.id === id);
    $('saved').textContent = `「${t.name}」にしました。`;
  }
  function mark() {
    document.querySelectorAll('.opt').forEach((o) => {
      const on = o.dataset.id === S.theme;
      o.classList.toggle('chosen', on); o.setAttribute('aria-checked', String(on));
      o.querySelector('.tick').textContent = on ? '✓ 使用中' : '';
    });
  }

  function build() {
    const grid = $('grid');
    grid.replaceChildren(...T.THEMES.map((t) => {
      const o = document.createElement('div');
      o.className = 'opt'; o.dataset.id = t.id; o.setAttribute('role', 'radio'); o.tabIndex = 0;
      const el = (tag, cls, text) => { const e = document.createElement(tag); if (cls) e.className = cls; if (text) e.textContent = text; return e; };
      const head = el('div', 'head');
      head.append(el('b', '', t.name), el('small', '', t.note), el('span', 'tick'));
      o.append(head, el('div', 'view'));
      o.onclick = () => pick(t.id);
      o.onkeydown = (e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); pick(t.id); } };
      o.querySelector('.view').append(preview(t.id));
      return o;
    }));
    // 絵の拡大率はテーマの CSS が決めるので、DOM に付けてから描く
    grid.querySelectorAll('.page').forEach(drawGirl2);
    fit(); mark();
  }

  document.querySelectorAll('.bar button').forEach((b) => b.onclick = () => {
    const key = b.dataset.scene ? 'scene' : 'face';
    S[key] = b.dataset.scene || b.dataset.face;
    document.querySelectorAll(`.bar button[data-${key}]`).forEach((x) => x.classList.toggle('on', x === b));
    build();
  });
  addEventListener('resize', fit);
  build();
})();
