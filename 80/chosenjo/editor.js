/* 台紙(sheet)の状態と操作。切れ端は {id, ch(字), v(版), x, y(台紙の座標・幅=100), k(大きさ), dr(足した傾き), z}
   だけを持ち、見た目は P.look(案, ch, v) から毎回決まる。これがそのまま保存・共有する中身になる。 */
const Editor = (() => {
  const BASE = 6.4, KEY = 'chosenjo.note.v1', H = 62.5;
  const sheet = document.getElementById('sheet'), box = sheet.querySelector('.stagebox'), layer = sheet.querySelector('.layer');
  const cabinetEl = () => document.getElementById('cabinet');
  let S = migrate(load()) || { tpl: 'A', cut: 'A', seed: 7, pieces: [], pull: {}, nextId: 1, z: 1 };
  let sel = null; const els = new Map();
  P.useImgs(S.imgs);                      // 手書きの画像(S.imgs)を P に渡す。S.imgs は保存のたびに「貼ってあるものだけ」に絞る
  const hist = History.make(100);         // 取り消し・やり直し。save() が1手ごとの区切り
  let gest = false, gseq = 0;             // 2本指の操作中は、ドラッグの移動を止める

  function load() { try { return JSON.parse(localStorage.getItem(KEY)); } catch (e) { return null; } }
  function migrate(s) {   // 旧形式(見た目 A〜D 1つ)を テンプレート×切れ端 に読み替える
    if (!s || !s.style) return s;
    const m = { A: ['A', 'A'], B: ['B', 'B'], C: ['A', 'B'], D: ['B', 'A'] }[s.style] || ['A', 'A'];
    s.tpl = m[0]; s.cut = m[1]; s.pieces.forEach(p => p.c = m[1]); delete s.style; return s;
  }
  const ser = () => JSON.stringify(S, (k, v) => k === 'imgs' ? undefined : v);   // 履歴用(画像は含めない)
  function persist() {
    const used = {}; S.pieces.forEach(p => { if (p.c === 'H' && P.imgs[p.v]) used[p.v] = P.imgs[p.v]; });
    S.imgs = used;
    try { localStorage.setItem(KEY, JSON.stringify(S)); } catch (e) { console.warn('保存できません(容量?)', e); }
  }
  function save() { persist(); if (hist.push(ser())) syncUndo(); }
  function syncUndo() {
    const u = document.getElementById('undo'), r = document.getElementById('redo');
    if (u) u.disabled = !hist.canUndo(); if (r) r.disabled = !hist.canRedo();
  }
  function restore(j) {
    if (j == null) return;
    S = JSON.parse(j); P.useImgs(S.imgs);
    if (sel != null && !byId(sel)) sel = null;
    render(); persist(); syncUndo(); Cabinet.render();
  }
  const undo = () => restore(hist.undo()), redo = () => restore(hist.redo());
  const byId = id => S.pieces.find(p => p.id === id);

  /* ---- 座標: 画面 ↔ 台紙(層の傾きを戻す) ---- */
  const unitPx = () => sheet.getBoundingClientRect().width / 100;
  function toLocal(ev) {
    const r = sheet.getBoundingClientRect(), u = r.width / 100, th = -P.layerRot(S.tpl) * Math.PI / 180;
    const dx = ev.clientX - (r.left + r.width / 2), dy = ev.clientY - (r.top + r.height / 2);
    return { x: 50 + (dx * Math.cos(th) - dy * Math.sin(th)) / u, y: H / 2 + (dx * Math.sin(th) + dy * Math.cos(th)) / u };
  }
  const inRect = (el, ev) => { const r = el.getBoundingClientRect(); return ev.clientX >= r.left && ev.clientX <= r.right && ev.clientY >= r.top && ev.clientY <= r.bottom; };

  /* ---- 描画 ---- */
  function place(p, pc, lk) { // 位置・大きさ・傾き
    pc.style.cssText = `position:absolute;left:${p.x}cqw;top:${p.y}cqw;font-size:${p.k}cqw;z-index:${p.z};transform:translate(-50%,-50%) rotate(${(lk.rot + p.dr).toFixed(2)}deg)`;
  }
  function drawPiece(p) {
    const { pc, lk } = P.el(p.c, p.ch, p.v);
    place(p, pc, lk); pc.dataset.id = p.id; pc.classList.toggle('sel', p.id === sel);
    pc.addEventListener('pointerdown', e => grab(e, p));
    els.set(p.id, { pc, lk }); layer.appendChild(pc);
  }
  function render() {
    P.stage(box, S.tpl, S.seed);
    layer.style.transform = `rotate(${P.layerRot(S.tpl)}deg)`;
    layer.innerHTML = ''; els.clear();
    S.pieces.forEach(drawPiece);
    document.querySelectorAll('[data-tpl]').forEach(b => b.classList.toggle('on', b.dataset.tpl === S.tpl));
    document.querySelectorAll('[data-cut]').forEach(b => b.classList.toggle('on', b.dataset.cut === S.cut));
    refreshTools();
  }
  function refresh(p) { const e = els.get(p.id); if (e) place(p, e.pc, e.lk); }
  function redraw(p) { const e = els.get(p.id); if (e) e.pc.remove(); drawPiece(p); }

  /* ---- 選択と操作 ---- */
  function select(id) {
    sel = id; els.forEach((e, k) => e.pc.classList.toggle('sel', k === id)); refreshTools();
  }
  function refreshTools() { document.querySelectorAll('#tools button').forEach(b => b.disabled = sel == null); }
  function top(p) { p.z = ++S.z; refresh(p); }
  function remove(id) { const e = els.get(id); if (e) e.pc.remove(); els.delete(id); S.pieces = S.pieces.filter(p => p.id !== id); if (sel === id) sel = null; refreshTools(); save(); }
  function act(name) {
    const p = byId(sel); if (!p) return;
    if (name === 'reroll') { if (p.c === 'H') return; p.v++; redraw(p); select(p.id); }
    else if (name === 'rl') p.dr -= 6;
    else if (name === 'rr') p.dr += 6;
    else if (name === 'sm') p.k = Math.max(2, p.k * .9);
    else if (name === 'lg') p.k = Math.min(30, p.k * 1.1);
    else if (name === 'top') top(p);
    else if (name === 'del') return remove(p.id);
    refresh(p); save();
  }

  /* ---- 台紙の上の切れ端をつまんで動かす。戸棚の上で離すと戸棚に戻る(=はがす) ---- */
  function grab(e, p) {
    e.preventDefault(); e.stopPropagation(); select(p.id); top(p);
    const pc = els.get(p.id).pc, start = toLocal(e); let ox = p.x - start.x, oy = p.y - start.y, seq = gseq;
    pc.setPointerCapture(e.pointerId);
    const mv = ev => {
      if (gest) return;
      const l = toLocal(ev); if (seq !== gseq) { ox = p.x - l.x; oy = p.y - l.y; seq = gseq; }   // 2本指のあとは持ち直し
      p.x = l.x + ox; p.y = l.y + oy; refresh(p); document.body.classList.toggle('over-cab', inRect(cabinetEl(), ev));
    };
    const up = ev => {
      pc.removeEventListener('pointermove', mv); pc.removeEventListener('pointerup', up);
      document.body.classList.remove('over-cab');
      if (inRect(cabinetEl(), ev)) remove(p.id); else save();
    };
    pc.addEventListener('pointermove', mv); pc.addEventListener('pointerup', up);
  }

  /* ---- 戸棚から引き出す(幽霊を指に付け、台紙の上で離したら貼る) ---- */
  function pull(ch, e, done, pick, cutId) {   // pick: 展開から選んだ版(省略なら山の一番上)。cutId='H' なら pick は手書きの画像 id
    e.preventDefault();
    const cut = cutId || S.cut, top0 = S.pull[ch] || 0, v = pick ?? top0, { pc, lk } = P.el(cut, ch, v), k = BASE;
    const g = pc; g.classList.add('ghost');
    const setPos = ev => g.style.cssText = `position:fixed;left:${ev.clientX}px;top:${ev.clientY}px;font-size:${k * unitPx()}px;z-index:9999;pointer-events:none;transform:translate(-50%,-50%) rotate(${(lk.rot + P.layerRot(S.tpl)).toFixed(2)}deg)`;
    setPos(e); document.body.appendChild(g);
    const mv = ev => setPos(ev);
    const fin = () => { document.removeEventListener('pointermove', mv); document.removeEventListener('pointerup', up); document.removeEventListener('pointercancel', fin); g.remove(); Gesture.hold(false); };
    const up = ev => {
      fin();
      if (inRect(sheet, ev)) {
        const l = toLocal(ev), p = { id: S.nextId++, c: cut, ch, v, x: l.x, y: l.y, k, dr: 0, z: ++S.z };
        S.pieces.push(p); if (cut !== 'H' && v === top0) S.pull[ch] = v + 1; drawPiece(p); select(p.id); save(); done && done();
      }
    };
    document.addEventListener('pointermove', mv); document.addEventListener('pointerup', up); document.addEventListener('pointercancel', fin);
  }

  /* ---- 文字から自動で貼る(テンプレートで「ちゃっちゃっと」) ---- */
  function auto(text) {
    const lines = text.split('\n').map(s => s.trim()).filter(Boolean); if (!lines.length) return;
    const T = P.TEMPLATES[S.tpl], innerW = T.paper ? 100 - 2 * T.paper.inset[1] : 100;
    const maxLen = Math.max(...lines.map(l => [...l].length)), base = Math.min(7.4, (innerW - 6) / maxLen / 1.5);
    const R = P.mulberry(S.seed), cnt = {}, lh = base * 1.75;
    S.pieces = []; S.pull = {};
    let y = H / 2 - lines.length * lh / 2 + lh / 2;
    lines.forEach(line => {
      const items = [...line].map(ch => {
        if (ch === ' ' || ch === '　') return { gap: base * .5 };
        const v = cnt[ch] = (cnt[ch] ?? -1) + 1, m = P.look(S.cut, ch, v).m;
        return { ch, v, w: base * m * 1.18 };
      });
      const W = items.reduce((a, it) => a + (it.gap ?? it.w) + base * .12, -base * .12);
      let x = 50 - W / 2;
      items.forEach(it => {
        if (it.gap) { x += it.gap + base * .12; return; }
        S.pieces.push({ id: S.nextId++, c: S.cut, ch: it.ch, v: it.v, x: x + it.w / 2, y: y + (R() - .5) * base * .3, k: base, dr: 0, z: ++S.z });
        x += it.w + base * .12;
        S.pull[it.ch] = Math.max(S.pull[it.ch] || 0, it.v + 1);
      });
      y += lh;
    });
    sel = null; render(); save();
  }

  function setTpl(id) { S.tpl = id; render(); save(); }                       // 台紙だけ替える(貼った切れ端はそのまま)
  function setCut(id) { S.cut = id; render(); save(); Cabinet.render(); }     // これから引く・貼る切れ端の種類
  function recutAll() { S.pieces.forEach(p => { if (p.c !== 'H') p.c = S.cut; }); render(); save(); }  // 貼ってある全部を今の種類に替える
  function clearAll() { S.pieces = []; S.pull = {}; sel = null; render(); save(); Cabinet.render(); }

  /* ---- つなぐ ---- */
  sheet.addEventListener('pointerdown', e => { if (!e.target.closest('.pc') && !Gesture.fingers()) select(null); });
  document.getElementById('undo').onclick = undo; document.getElementById('redo').onclick = redo;
  document.querySelectorAll('[data-tpl]').forEach(b => b.onclick = () => setTpl(b.dataset.tpl));
  document.querySelectorAll('[data-cut]').forEach(b => b.onclick = () => setCut(b.dataset.cut));
  document.getElementById('recut').onclick = recutAll;
  document.querySelectorAll('#tools [data-act]').forEach(b => b.onclick = () => act(b.dataset.act));
  document.getElementById('auto').onclick = () => auto(document.getElementById('txt').value);
  document.getElementById('clear').onclick = clearAll;
  document.getElementById('reseed').onclick = () => { S.seed = Math.floor(Math.random() * 1e6); render(); save(); };
  window.addEventListener('keydown', e => {
    if (/INPUT|TEXTAREA/.test(document.activeElement.tagName)) return;
    if (e.metaKey || e.ctrlKey) {   // Cmd/Ctrl+Z = 取り消し、+Shift または Ctrl+Y = やり直し(それ以外の Cmd/Ctrl は素通し)
      const z = e.key.toLowerCase();
      if (z === 'z') { e.preventDefault(); e.shiftKey ? redo() : undo(); } else if (z === 'y') { e.preventDefault(); redo(); }
      return;
    }
    if (e.altKey) return;
    const k = { Delete: 'del', Backspace: 'del', r: 'reroll', '[': 'rl', ']': 'rr', '-': 'sm', '=': 'lg', '+': 'lg' }[e.key];
    if (k) { e.preventDefault(); act(k); }
  });

  hist.reset(ser()); render(); syncUndo();
  return {
    cut: () => S.cut, pullCount: ch => S.pull[ch] || 0, pull, render,
    selected: () => byId(sel), refresh, commit: save,                    // gesture.js(2本指)から使う
    setGesture: b => { gest = b; gseq++; },
    undo, redo, note: () => S,                                           // 確かめ・共有用(S.imgs は貼ってある手書きだけ)
  };
})();
