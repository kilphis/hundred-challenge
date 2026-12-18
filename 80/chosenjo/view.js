/* 読み取り専用の描画。View.render(el, note) で el の中に台紙を作って note を描く。
   幅は el に合わせ、高さは幅×0.625。操作のイベントは付けない。
   pieces.js(P)の後に読み込む。view.css と Web フォントは、無ければここで読み込む。 */
const View = (() => {
  const base = (document.currentScript && document.currentScript.src) || location.href;
  const FONT_HREF = 'https://fonts.googleapis.com/css2?family=Dela+Gothic+One&family=Shippori+Mincho+B1:wght@800&family=Reggae+One&family=Zen+Maru+Gothic:wght@900&family=Kaisei+Decol:wght@700&family=Yusei+Magic&family=Rampart+One&display=swap';
  const link = href => {
    if ([...document.querySelectorAll('link[rel=stylesheet]')].some(l => l.href === href || l.href.endsWith('/view.css') && href.endsWith('/view.css'))) return;
    const l = document.createElement('link'); l.rel = 'stylesheet'; l.href = href; document.head.appendChild(l);
  };
  link(new URL('view.css', base).href);
  if (!document.querySelector('link[href*="fonts.googleapis.com/css2"]')) link(FONT_HREF);

  /* 見本(保存が無いとき用) */
  const SAMPLE = (() => {
    const rows = [['今夜零時', 24], ['あなたの大切な', 40], ['ものを頂きに参ります', 54]];
    const ps = []; let id = 1, z = 1;
    rows.forEach(([t, y], r) => [...t].forEach((ch, i) => ps.push({
      id: id++, ch, v: (i * 3 + r) % 4, c: r === 1 ? 'B' : 'A',
      x: 50 + (i - (t.length - 1) / 2) * (r === 0 ? 11.5 : 8.6) + (i % 2 ? .4 : -.4), y: y - 12 + (i % 3) * .6,
      k: r === 0 ? 7.2 : 5.4, dr: ((i * 37 + r * 11) % 9) - 4, z: z++ })));
    return { tpl: 'A', cut: 'A', seed: 7, pieces: ps, pull: {}, nextId: id, z };
  })();

  /* ノイズ画像。url(#n) を含む生の data URI は画像化ライブラリが読み違えるので、base64 にして渡す */
  const NOISE = `url("data:image/svg+xml;base64,${btoa("<svg xmlns='http://www.w3.org/2000/svg' width='120' height='120'><filter id='n'><feTurbulence type='fractalNoise' baseFrequency='.85' numOctaves='2'/><feColorMatrix values='0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 .5 0'/></filter><rect width='120' height='120' filter='url(#n)'/></svg>")}")`;

  function render(el, note) {
    note = note || SAMPLE;
    if (P.useImgs) P.useImgs(note.imgs);   // 手書きの切れ端の画像
    el.classList.add('vw'); el.innerHTML = '';
    const card = document.createElement('div'); card.className = 'vw-card';
    const box = document.createElement('div'); box.className = 'stagebox';
    const layer = document.createElement('div'); layer.className = 'layer';
    card.style.setProperty('--noise', NOISE); card.append(box, layer); el.appendChild(card);
    const tpl = note.tpl || 'A';
    P.stage(box, tpl, note.seed || 1);
    layer.style.transform = `rotate(${P.layerRot(tpl)}deg)`;
    for (const p of note.pieces || []) {
      const { pc, lk } = P.el(p.c, p.ch, p.v);
      pc.style.cssText = `position:absolute;left:${p.x}cqw;top:${p.y}cqw;font-size:${p.k}cqw;z-index:${p.z};transform:translate(-50%,-50%) rotate(${(lk.rot + (p.dr || 0)).toFixed(2)}deg)`;
      layer.appendChild(pc);
    }
    return el;
  }

  /* CSS とフォントの読み込み完了を待つ(画像化の前に呼ぶ) */
  async function ready(note) {
    await Promise.all([...document.querySelectorAll('link[rel=stylesheet]')].map(l => l.sheet ? 0 : new Promise(r => { l.addEventListener('load', r); l.addEventListener('error', r); setTimeout(r, 4000); })));
    try {
      /* 使う字体×字を先に読み込ませる(未使用の Web フォントは、そのままだと document.fonts.ready に含まれない) */
      if (note) await Promise.all((note.pieces || []).map(p => { const f = P.look(p.c, p.ch, p.v).font; return document.fonts.load(`${f.w} 40px ${f.f}`, p.ch); }));
      await document.fonts.ready;
    } catch (e) {}
  }
  return { render, ready, SAMPLE };
})();
