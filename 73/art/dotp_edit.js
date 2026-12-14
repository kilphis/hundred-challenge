// dotp_edit.js — dotp の形の数値(GEO)をマウスで動かす編集パネル。dotp_engine / dotp_defs / dotp_char の後に読む。
// GEO の中身を自動で拾う(新しい部品が GEO に増えても、ここは直さなくてよい)。保存は localStorage、返すときは「変更した値」をコピー。
(() => {
  const LABEL = { face: '顔', hairBack: '後ろ髪', bangs: '前髪の外形', bangStrands: '前髪の流れ線', bangLights: '前髪の光', sideLock: '触覚', ahoge: 'アホ毛',
    neck: '首', phone: 'ヘッドホン', torso: '胴', tee: 'Tシャツ', vNeck: 'Vネック', pantsFolds: 'ズボンの折り目', pocket: 'ポケット', chick: 'ひよこ',
    shoe: '靴', bodyFolds: '服のしわ', armFolds: '腕のしわ' };
  const HEAD = ['face', 'hairBack', 'bangs', 'bangStrands', 'bangLights', 'sideLock', 'ahoge', 'neck'];
  const RADII = new Set(['r', 'fr', 'kr', 'sr', 'thr']);                         // [x,y] に見えて半径の組
  const VIEWS = { head: { crop: [8, 0, 48, 48], scale: 13, name: '顔アップ' }, full: { crop: [0, 0, 64, 114], scale: 7, name: '全身' } };
  const $ = id => document.getElementById(id);
  const S = { hair: 'white', outfit: 'cardigan', face: 'jito', view: 'head', sel: 'bangs', grid: false };

  const isPt = v => Array.isArray(v) && v.length === 2 && typeof v[0] === 'number' && typeof v[1] === 'number';
  const get = (o, p) => p.reduce((a, k) => a[k], o);
  const put = (o, p, v) => { get(o, p.slice(0, -1))[p[p.length - 1]] = v; };
  const pstr = p => p.map(k => (typeof k === 'number' ? `[${k}]` : `.${k}`)).join('');
  const walk = (v, path, onPt, onNum) => {
    if (typeof v === 'number') { if (Math.abs(v) <= 200) onNum(path); }          // 0xrrggbb の色は除く
    else if (isPt(v) && !RADII.has(path[path.length - 1])) onPt(path);
    else if (Array.isArray(v)) v.forEach((x, i) => walk(x, [...path, i], onPt, onNum));
    else if (v && typeof v === 'object') for (const k in v) walk(v[k], [...path, k], onPt, onNum);
  };
  const keys = [...HEAD.filter(k => k in GEO), ...Object.keys(GEO).filter(k => !HEAD.includes(k))];
  const parts = Object.fromEntries(keys.map(k => { const g = { pts: [], nums: [] }; walk(GEO[k], [k], p => g.pts.push(p), p => g.nums.push(p)); return [k, g]; }));

  // ---- 元の値・保存・履歴 ----
  const snapJSON = () => JSON.stringify(GEO);
  const ORIG = snapJSON(), ORIGO = JSON.parse(ORIG);
  const storeKey = 'dotp_edit:' + ORIG.length + ':' + [...ORIG].reduce((h, c) => (h * 31 + c.charCodeAt(0)) | 0, 7);   // 元の定義が変わったら保存を捨てる
  const apply = json => { const o = JSON.parse(json); for (const k in o) GEO[k] = o[k]; };
  try { const saved = localStorage.getItem(storeKey); if (saved) apply(saved); } catch (e) { /* 保存なし */ }
  const hist = [];
  const snap = () => { hist.push(snapJSON()); if (hist.length > 100) hist.shift(); };

  // ---- 絵 ----
  let queued = false;
  const redraw = () => { if (!queued) { queued = true; requestAnimationFrame(() => { queued = false; render(); }); } };
  function render() {
    const V = VIEWS[S.view], [sx, sy, sw, sh] = V.crop, cv = $('cv'), ov = $('ov');
    try {
      const a = [S.hair, S.outfit, S.face]; if (drawGirl.length > 3) a.push('stand');
      const src = DP.toCanvas(drawGirl(...a));
      cv.width = sw * V.scale; cv.height = sh * V.scale;
      const g = cv.getContext('2d'); g.imageSmoothingEnabled = false; g.drawImage(src, sx, sy, sw, sh, 0, 0, cv.width, cv.height);
      $('err').textContent = '';
    } catch (e) { $('err').textContent = '描画エラー: ' + e.message + '(dotp_char.js がまだ追従していない可能性)'; }
    ov.setAttribute('viewBox', `${sx} ${sy} ${sw} ${sh}`); ov.setAttribute('width', cv.width); ov.setAttribute('height', cv.height);
    $('grid').setAttribute('visibility', S.grid ? 'visible' : 'hidden');
    placeHandles(); updateOut(); save();
  }
  function save() { try { localStorage.setItem(storeKey, snapJSON()); } catch (e) { /* 保存なし */ } }

  // ---- 点(ハンドル) ----
  const SVGNS = 'http://www.w3.org/2000/svg';
  function buildHandles() {
    const hs = $('hs'); hs.innerHTML = '';
    parts[S.sel].pts.forEach(p => {
      const c = document.createElementNS(SVGNS, 'circle'); c.setAttribute('r', S.view === 'head' ? 0.55 : 0.8);
      c.innerHTML = `<title>GEO${pstr(p)}</title>`; c._p = p; hs.append(c); c.addEventListener('pointerdown', e => dragStart(e, c));
    });
    placeHandles();
  }
  function placeHandles() { $('hs').childNodes.forEach(c => { const [x, y] = get(GEO, c._p); c.setAttribute('cx', x); c.setAttribute('cy', y); }); }
  let drag = null;
  function dragStart(e, c) { e.preventDefault(); snap(); drag = c; c.setPointerCapture(e.pointerId); c.onpointermove = dragMove; c.onpointerup = () => { drag = null; c.onpointermove = null; }; }
  function dragMove(e) {
    if (!drag) return;
    const ov = $('ov'), pt = ov.createSVGPoint(); pt.x = e.clientX; pt.y = e.clientY;
    const q = pt.matrixTransform(ov.getScreenCTM().inverse()), st = e.shiftKey ? 0.5 : 0.1, r = v => Math.round(v / st) * st;
    const v = [+r(q.x).toFixed(1), +r(q.y).toFixed(1)]; put(GEO, drag._p, v);
    $('status').textContent = `GEO${pstr(drag._p)} = [${v[0]}, ${v[1]}]`; redraw();
  }

  // ---- 数値スライダー ----
  function buildSliders() {
    const box = $('sliders'); box.innerHTML = '';
    parts[S.sel].nums.forEach(p => {
      const v0 = get(ORIGO, p), span = Math.max(3, Math.abs(v0) * 0.4), row = document.createElement('div'); row.className = 'sl';
      row.innerHTML = `<label>${pstr(p.slice(1)).replace(/^\./, '')}</label><input type="range" min="${(v0 - span).toFixed(1)}" max="${(v0 + span).toFixed(1)}" step="0.1" value="${get(GEO, p)}"><span class="v">${get(GEO, p)}</span>`;
      const inp = row.querySelector('input'); inp.addEventListener('pointerdown', snap); inp.addEventListener('keydown', snap);
      inp.addEventListener('input', () => { put(GEO, p, +inp.value); row.querySelector('.v').textContent = (+inp.value).toFixed(1); redraw(); });
      box.append(row);
    });
  }

  // ---- 出力(変更した値) ----
  function updateOut() {
    const lines = [];
    for (const k in GEO) if (JSON.stringify(GEO[k]) !== JSON.stringify(ORIGO[k])) lines.push(`GEO.${k} = ${JSON.stringify(GEO[k])};`);
    $('out').value = lines.length ? lines.join('\n') : '(まだ変更なし)';
    document.querySelectorAll('#parts button').forEach(b => b.classList.toggle('changed', JSON.stringify(GEO[b.dataset.k]) !== JSON.stringify(ORIGO[b.dataset.k])));
  }

  // ---- 画面の部品 ----
  function group(label, key, opts) {
    const g = document.createElement('div'); g.className = 'grp'; g.innerHTML = `<b>${label}</b>`;
    opts.forEach(([v, name]) => { const b = document.createElement('button'); b.textContent = name; b.className = S[key] === v ? 'on' : '';
      b.onclick = () => { S[key] = v; build(); if (key === 'view') buildHandles(); render(); }; g.append(b); });
    return g;
  }
  function build() {
    const bar = $('bar'); bar.innerHTML = '';
    bar.append(group('髪', 'hair', Object.entries(HAIRS).map(([k, v]) => [k, v.name])), group('服', 'outfit', Object.entries(OUTFITS).map(([k, v]) => [k, v.name])),
      group('表情', 'face', Object.entries(FACES).map(([k, v]) => [k, v.name])), group('見え方', 'view', Object.entries(VIEWS).map(([k, v]) => [k, v.name])),
      group('格子', 'grid', [[false, 'なし'], [true, 'あり']]));
    const ps = $('parts'); ps.innerHTML = '';
    keys.forEach(k => { const b = document.createElement('button'); b.dataset.k = k; b.textContent = LABEL[k] || k; b.className = S.sel === k ? 'on' : '';
      b.onclick = () => { S.sel = k; build(); buildHandles(); buildSliders(); render(); }; ps.append(b); });
  }
  $('copy').onclick = () => navigator.clipboard.writeText($('out').value);
  const undo = () => { const s = hist.pop(); if (s) { apply(s); buildSliders(); render(); } };
  $('undo').onclick = undo;
  $('reset').onclick = () => { snap(); apply(ORIG); buildSliders(); render(); };
  document.addEventListener('keydown', e => { if ((e.metaKey || e.ctrlKey) && e.key === 'z') { e.preventDefault(); undo(); } });
  const css = document.createElement('style'); css.textContent = '#parts button.changed{border-color:#e08a2a;box-shadow:inset 0 -3px 0 #e08a2a}'; document.head.append(css);

  build(); buildHandles(); buildSliders(); render();
  window.__dotpEdit = { S, GEO, parts, hist };   // 動作確認用
})();
