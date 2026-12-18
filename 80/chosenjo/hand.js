/* 手書きの切れ端(自分で切った紙の写真)。editor.js・gesture.js の後、cabinet.js の前に読み込む。
   Hand.list() = 戸棚の「手書き」に並ぶ [{id, ch, url}]。Hand.open() = 写真を読み込み→矩形で切り抜く→字を入れる→追加。
   画像は長辺 LONG px に縮めて webp(だめなら jpeg)にし、dataURL で localStorage('chosenjo.hand.v1') に持つ。
   貼った切れ端は c:'H', v:画像id で、画像そのものは note.imgs[画像id] に入る(editor.js が貼ってある分だけに絞る)。 */
const Hand = (() => {
  const LONG = 240, KEY = 'chosenjo.hand.v1', MAXLIB = 80;
  let lib = [];
  try { lib = JSON.parse(localStorage.getItem(KEY)) || []; } catch (e) { lib = []; }
  P.useImgs(Object.fromEntries(lib.map(it => [it.id, it.url])));
  const store = () => { try { localStorage.setItem(KEY, JSON.stringify(lib)); return true; } catch (e) { return false; } };

  function add(ch, url) {
    const id = 'h' + P.hash(url).toString(36) + lib.length.toString(36);
    lib.unshift({ id, ch: ch || '', url }); if (lib.length > MAXLIB) lib.length = MAXLIB;
    P.useImgs({ [id]: url }); return store();
  }
  function remove(id) { lib = lib.filter(it => it.id !== id); store(); }

  /* 画像(img/canvas)の矩形 r={x,y,w,h}(元画像の座標)を切り抜き、長辺 LONG に縮めて dataURL にする */
  function cut(src, r) {
    const s = Math.min(1, LONG / Math.max(r.w, r.h)), c = document.createElement('canvas');
    c.width = Math.max(1, Math.round(r.w * s)); c.height = Math.max(1, Math.round(r.h * s));
    c.getContext('2d').drawImage(src, r.x, r.y, r.w, r.h, 0, 0, c.width, c.height);
    let u = c.toDataURL('image/webp', .82);
    if (!u.startsWith('data:image/webp')) u = c.toDataURL('image/jpeg', .85);
    return u;
  }

  /* ---- 切り抜きのダイアログ ---- */
  function open() {
    const inp = document.createElement('input'); inp.type = 'file'; inp.accept = 'image/*';
    inp.onchange = () => { const f = inp.files[0]; if (f) fromFile(f); };
    inp.click();
  }
  function fromFile(file) {
    const img = new Image(), url = URL.createObjectURL(file);
    img.onload = () => { URL.revokeObjectURL(url); dialog(img); };
    img.onerror = () => alert('画像を読めませんでした');
    img.src = url;
  }
  function dialog(img) {
    const W = img.naturalWidth, Hh = img.naturalHeight, m = document.createElement('div'); m.className = 'hd-back';
    m.innerHTML = `<div class="hd"><div class="hd-t">切れ端を切り抜く <small>写真の上をなぞって四角で囲みます(何枚でも)</small></div>
      <div class="hd-c"><canvas></canvas></div>
      <div class="hd-r"><label>どの字?(なくても可) <input type="text" maxlength="2" size="3" class="hd-ch"></label>
      <button class="hd-all">全体を使う</button><button class="hd-ok" disabled>切り抜いて戸棚へ</button>
      <span class="hd-n"></span><button class="hd-x">閉じる</button></div></div>`;
    const cv = m.querySelector('canvas'), ctx = cv.getContext('2d'), ok = m.querySelector('.hd-ok'), n = m.querySelector('.hd-n'), chi = m.querySelector('.hd-ch');
    const sc = Math.min(1, 900 / W); cv.width = Math.round(W * sc); cv.height = Math.round(Hh * sc);
    let box = null, cnt = 0, a = null;
    const draw = () => {
      ctx.drawImage(img, 0, 0, cv.width, cv.height);
      if (box) {
        ctx.fillStyle = 'rgba(0,0,0,.45)'; ctx.fillRect(0, 0, cv.width, cv.height);
        ctx.drawImage(img, box.x / sc, box.y / sc, box.w / sc, box.h / sc, box.x, box.y, box.w, box.h);
        ctx.strokeStyle = '#2a7fff'; ctx.lineWidth = 2; ctx.setLineDash([6, 4]); ctx.strokeRect(box.x, box.y, box.w, box.h);
      }
    };
    const pos = e => { const r = cv.getBoundingClientRect(); return { x: Math.min(cv.width, Math.max(0, (e.clientX - r.left) * cv.width / r.width)), y: Math.min(cv.height, Math.max(0, (e.clientY - r.top) * cv.height / r.height)) }; };
    cv.onpointerdown = e => { a = pos(e); cv.setPointerCapture(e.pointerId); box = null; draw(); };
    cv.onpointermove = e => {
      if (!a) return; const b = pos(e);
      box = { x: Math.min(a.x, b.x), y: Math.min(a.y, b.y), w: Math.abs(a.x - b.x), h: Math.abs(a.y - b.y) };
      ok.disabled = box.w < 6 || box.h < 6; draw();
    };
    cv.onpointerup = () => { a = null; };
    m.querySelector('.hd-all').onclick = () => { box = { x: 0, y: 0, w: cv.width, h: cv.height }; ok.disabled = false; draw(); };
    ok.onclick = () => {
      if (!box) return;
      const good = add(chi.value.trim(), cut(img, { x: box.x / sc, y: box.y / sc, w: box.w / sc, h: box.h / sc }));
      cnt++; n.textContent = `${cnt} 枚追加${good ? '' : '(容量いっぱいで保存できませんでした)'}`;
      box = null; ok.disabled = true; chi.value = ''; draw(); Cabinet.render();
    };
    m.querySelector('.hd-x').onclick = () => m.remove();
    m.addEventListener('pointerdown', e => { if (e.target === m) m.remove(); });
    document.body.appendChild(m); draw();
  }
  return { list: () => lib, add, remove, open, cut };
})();
