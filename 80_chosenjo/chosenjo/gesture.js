/* 指の操作。editor.js の後・cabinet.js の前に読み込む。
   ・Gesture.press(el, fn, onTap): マウス/ペンはすぐ fn(e)(onTap があれば、6px 動かしたら fn・動かさず離したら onTap)。指は約 250ms 押したままで fn を呼ぶ(それより前に 8px 動いたら
     ただのスクロール)。戸棚の山をつまむのに使う。fn には clientX/clientY を持つ擬似イベントが渡る。
   ・Gesture.hold(true): 指でつまんでいる間、ページが一緒にスクロールしないようにする。
   ・2本指のつまみ/ひねり: 台紙で選んでいる切れ端の大きさ(k)と傾き(dr)を変える。離したら1手として履歴に積む。 */
const Gesture = (() => {
  const LONG = 250, SLOP = 8, DRAG = 6;
  let held = false;
  document.addEventListener('touchmove', e => { if (held && e.cancelable) e.preventDefault(); }, { passive: false });

  /* onTap を渡すと「クリック(動かさず離す)=onTap、ドラッグ(6px 動かす)=fn」を区別する。
     渡さなければ従来どおり(マウスは押した瞬間に fn)。 */
  function press(el, fn, onTap) {
    el.addEventListener('contextmenu', e => e.preventDefault());
    el.addEventListener('pointerdown', e => {
      e.stopPropagation();
      if (e.pointerType !== 'touch') {
        if (!onTap) return fn(e);
        e.preventDefault();                               // 文字の選択・ブラウザ標準のドラッグを止める
        const x0 = e.clientX, y0 = e.clientY, id = e.pointerId;
        const off = () => { window.removeEventListener('pointermove', mv); window.removeEventListener('pointerup', up); window.removeEventListener('pointercancel', off); };
        const mv = ev => { if (ev.pointerId === id && Math.hypot(ev.clientX - x0, ev.clientY - y0) > DRAG) { off(); fn(ev); } };
        const up = ev => { if (ev.pointerId === id) { off(); onTap(ev); } };
        window.addEventListener('pointermove', mv); window.addEventListener('pointerup', up); window.addEventListener('pointercancel', off);
        return;
      }
      let x = e.clientX, y = e.clientY; const x0 = x, y0 = y, id = e.pointerId;
      let moved = false;
      const stop = () => { clearTimeout(t); el.classList.remove('arm'); window.removeEventListener('pointermove', mv); window.removeEventListener('pointerup', tap); window.removeEventListener('pointercancel', stop); };
      const tap = ev => { if (ev.pointerId !== id) return; const ok = !moved; stop(); if (ok && onTap) onTap(ev); };   // 長押しの前に、動かさず離した=タップ
      const mv = ev => { if (ev.pointerId !== id) return; x = ev.clientX; y = ev.clientY; if (Math.hypot(x - x0, y - y0) > SLOP) { moved = true; stop(); } };
      const t = setTimeout(() => {
        stop(); hold(true); if (navigator.vibrate) navigator.vibrate(12);
        fn({ clientX: x, clientY: y, pointerId: id, pointerType: 'touch', preventDefault() {} });
      }, LONG);
      el.classList.add('arm');
      window.addEventListener('pointermove', mv); window.addEventListener('pointerup', tap); window.addEventListener('pointercancel', stop);
    });
  }
  function hold(b) { held = b; }

  /* ---- 2本指 ---- */
  const sheet = document.getElementById('sheet'), pts = new Map();
  let pin = null;
  const two = () => { const [a, b] = [...pts.values()]; return { d: Math.hypot(a.x - b.x, a.y - b.y) || 1, ang: Math.atan2(b.y - a.y, b.x - a.x) * 180 / Math.PI }; };
  sheet.addEventListener('pointerdown', e => {
    if (e.pointerType !== 'touch') return;
    pts.set(e.pointerId, { x: e.clientX, y: e.clientY });
    const p = Editor.selected();
    if (pts.size === 2 && p) { const t = two(); pin = { p, d0: t.d, a0: t.ang, k0: p.k, dr0: p.dr }; Editor.setGesture(true); }
  }, true);
  window.addEventListener('pointermove', e => {
    const q = pts.get(e.pointerId); if (!q) return; q.x = e.clientX; q.y = e.clientY;
    if (!pin || pts.size !== 2) return;
    const t = two(); let da = t.ang - pin.a0; da = ((da + 540) % 360) - 180;
    pin.p.k = Math.min(30, Math.max(2, pin.k0 * t.d / pin.d0)); pin.p.dr = pin.dr0 + da;
    Editor.refresh(pin.p);
  });
  const end = e => {
    if (!pts.delete(e.pointerId)) return;
    if (pin && pts.size < 2) { pin = null; Editor.setGesture(false); Editor.commit(); }
  };
  window.addEventListener('pointerup', end); window.addEventListener('pointercancel', end);

  return { press, hold, fingers: () => pts.size };
})();
