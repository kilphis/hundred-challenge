/* note → 画像。Snap.png(note, widthPx) → Promise<Blob> / Snap.canvas(note, widthPx) → Promise<HTMLCanvasElement>
   画面外に View.render してから modern-screenshot で画像にする。pieces.js・view.js の後に読み込む。
   作成画面には「画像で保存」ボタンを差し込む。 */
const Snap = (() => {
  const BASE = (document.currentScript && document.currentScript.src) || location.href;
  const LIB = 'https://cdn.jsdelivr.net/npm/modern-screenshot@4.4.39/dist/index.js';
  let libP = null;
  const lib = () => libP || (libP = window.modernScreenshot ? Promise.resolve(window.modernScreenshot) : new Promise((ok, ng) => {
    const s = document.createElement('script'); s.src = LIB; s.onload = () => ok(window.modernScreenshot); s.onerror = () => ng(new Error('modern-screenshot を読めません')); document.head.appendChild(s);
  }));

  /* 字体を base64 で埋め込んだ CSS。画像化ライブラリに自力で探させると日本語字体を取りこぼして fallback になるので、こちらから渡す */
  let fontP = null;
  const toDataUrl = blob => new Promise((ok, ng) => { const r = new FileReader(); r.onload = () => ok(r.result); r.onerror = ng; r.readAsDataURL(blob); });
  const fontCss = () => fontP || (fontP = (async () => {
    const href = new URL('fonts/fonts.css', BASE).href;
    const css = await (await fetch(href)).text(), urls = [...new Set([...css.matchAll(/url\(([^)]+)\)/g)].map(m => m[1]))];
    const map = new Map(await Promise.all(urls.map(async u => [u, await toDataUrl(await (await fetch(new URL(u, href))).blob())])));
    return css.replace(/url\(([^)]+)\)/g, (m, u) => `url(${map.get(u)})`);
  })().catch(e => { fontP = null; throw e; }));

  async function canvas(note, widthPx = 1600) {
    const [ms, cssText] = await Promise.all([lib(), fontCss()]);
    const host = document.createElement('div');
    host.style.cssText = `position:fixed;left:-99999px;top:0;width:${widthPx}px;pointer-events:none`;
    document.body.appendChild(host);
    try {
      View.render(host, note);
      await View.ready(note);
      await new Promise(r => setTimeout(r, 60)); // 描画の落ち着き待ち(rAF は非表示タブで止まるので使わない)
      const card = host.firstElementChild;
      return await ms.domToCanvas(card, { width: widthPx, height: Math.round(widthPx * .625), scale: 1, font: { cssText }, style: { position: 'relative' } });
    } finally { host.remove(); }
  }
  const png = async (note, widthPx) => { const c = await canvas(note, widthPx); return new Promise((ok, ng) => c.toBlob(b => b ? ok(b) : ng(new Error('PNG にできません')), 'image/png')); };

  function load() { try { return JSON.parse(localStorage.getItem('chosenjo.note.v1')); } catch (e) { return null; } }
  function addButton() {
    const seg = [...document.querySelectorAll('header .seg')].pop(); if (!seg) return;
    const b = document.createElement('button'); b.id = 'savepng'; b.textContent = '画像で保存';
    b.onclick = async () => {
      const t = b.textContent; b.disabled = true; b.textContent = '作っています…';
      try {
        const blob = await png(load(), 1600), a = document.createElement('a');
        a.href = URL.createObjectURL(blob); a.download = 'chosenjo.png'; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 4000);
      } catch (e) { alert('画像にできませんでした: ' + e.message); }
      b.disabled = false; b.textContent = t;
    };
    seg.appendChild(b);
  }
  if (document.querySelector('header .seg')) addButton();
  return { png, canvas };
})();
