// dotp_edit.js — dotp の形の数値(GEO・POSES・LEGS・SCENE)をマウスで動かす編集パネル。dotp_engine / dotp_defs / dotp_char の後に読む。
// 中身を自動で拾う(新しい部品やポーズが増えても、ここは直さなくてよい)。保存は localStorage、返すときは「変更した値」をコピー。
// 部品の名前は 'GEO.bangs' / 'POSES.lean' / 'LEGS.lean' / 'SCENE.wall' の形。ポーズの部品を選ぶと、そのポーズに切り替わる。
(() => {
  const LABEL = { face: '顔', hairBack: '後ろ髪', bangs: '前髪の外形', bangStrands: '前髪の流れ線', bangLights: '前髪の光', sideLock: '触覚', ahoge: 'アホ毛',
    neck: '首', phone: 'ヘッドホン', torso: '胴', tee: 'Tシャツ', vNeck: 'Vネック', pantsFolds: 'ズボンの折り目', pocket: 'ポケット', chick: 'ひよこ',
    shoe: '靴', bodyFolds: '服のしわ', armFolds: '腕のしわ' };
  const ROOTS = { GEO, POSES, LEGS, SCENE };
  const ROOT_NAME = { POSES: 'ポーズ・体と腕', LEGS: 'ポーズ・脚と靴', SCENE: '背景' };
  const HEAD = ['face', 'hairBack', 'bangs', 'bangStrands', 'bangLights', 'sideLock', 'ahoge', 'neck'];
  const RADII = new Set(['r', 'fr', 'kr', 'sr', 'thr']);                         // [x,y] に見えて半径の組
  const VIEWS = { head: { crop: [8, 0, 48, 48], scale: 13, name: '顔アップ' }, full: { crop: [0, 0, 64, 114], scale: 7, name: '全身' } };
  const $ = id => document.getElementById(id);
  const S = { hair: 'white', outfit: 'cardigan', face: 'jito', pose: 'stand', view: 'head', sel: 'GEO.bangs', grid: false };

  const isPt = v => Array.isArray(v) && v.length === 2 && typeof v[0] === 'number' && typeof v[1] === 'number';
  const get = (o, p) => p.reduce((a, k) => a[k], o);
  const put = (o, p, v) => { get(o, p.slice(0, -1))[p[p.length - 1]] = v; };
  const pstr = p => p[0] + p.slice(1).map(k => (typeof k === 'number' ? `[${k}]` : `.${k}`)).join('');
  const pkey = p => p[0] + '.' + p[1];                                           // 部品の名前('GEO.bangs')
  const pk = k => { const i = k.indexOf('.'); return [k.slice(0, i), k.slice(i + 1)]; };
  const walk = (v, path, onPt, onNum) => {
    if (typeof v === 'number') { if (Math.abs(v) <= 200) onNum(path); }          // 0xrrggbb の色は除く
    else if (isPt(v) && !RADII.has(path[path.length - 1])) onPt(path);
    else if (Array.isArray(v)) v.forEach((x, i) => walk(x, [...path, i], onPt, onNum));
    else if (v && typeof v === 'object') for (const k in v) walk(v[k], [...path, k], onPt, onNum);
  };
  const keys = [...HEAD.filter(k => k in GEO), ...Object.keys(GEO).filter(k => !HEAD.includes(k))].map(k => 'GEO.' + k);
  ['POSES', 'LEGS', 'SCENE'].forEach(r => Object.keys(ROOTS[r]).forEach(k => keys.push(r + '.' + k)));
  const parts = Object.fromEntries(keys.map(key => { const [r, k] = pk(key), g = { pts: [], nums: [] }; walk(ROOTS[r][k], [r, k], p => g.pts.push(p), p => g.nums.push(p)); return [key, g]; }));
  const label = key => { const [r, k] = pk(key); if (r === 'GEO') return LABEL[k] || k; const n = r === 'SCENE' ? k : (POSES[k] && POSES[k].name) || k; return `${ROOT_NAME[r]}:${n}`; };
  const poseOf = key => { const [r, k] = pk(key); return r === 'SCENE' ? (k === 'wall' ? 'lean' : 'sit') : r === 'GEO' ? null : k; };

  // 点の座標の変換。絵の中では 地面 / 体 / 頭 で動き方が違う(dotp_char.js の ground / body / head と同じ)。ハンドルは絵に重ねて出すので同じ変換を通す
  const frameOf = key => {
    const [r, k] = pk(key), P = POSES[S.pose], u = P.up;
    if (r === 'LEGS' || r === 'SCENE' || (r === 'GEO' && ['pantsFolds', 'pocket', 'chick', 'shoe'].includes(k))) return { ox: 0, oy: 0, k: 0 };
    if (r === 'GEO' && HEAD.includes(k)) return { ox: u.ox + P.head.dx, oy: u.oy + P.head.dy, k: u.k };
    return { ox: u.ox, oy: u.oy, k: u.k };
  };
  const toScr = (t, [x, y]) => [x + t.ox + t.k * (73 - y), y + t.oy];
  const fromScr = (t, [x, y]) => { const yy = y - t.oy; return [x - t.ox - t.k * (73 - yy), yy]; };

  // ---- 元の値・保存・履歴 ----
  const snapJSON = () => JSON.stringify(ROOTS);
  const ORIG = snapJSON(), ORIGO = JSON.parse(ORIG);
  const storeKey = 'dotp_edit:' + ORIG.length + ':' + [...ORIG].reduce((h, c) => (h * 31 + c.charCodeAt(0)) | 0, 7);   // 元の定義が変わったら保存を捨てる
  const apply = json => { const o = JSON.parse(json); for (const r in o) for (const k in o[r]) ROOTS[r][k] = o[r][k]; };
  apply(ORIG);                                                                   // 共有している配列(ARM_R など)を、ポーズごとの別の値にしておく
  try { const saved = localStorage.getItem(storeKey); if (saved) apply(saved); } catch (e) { /* 保存なし */ }
  const hist = [];
  const snap = () => { hist.push(snapJSON()); if (hist.length > 100) hist.shift(); };

  // ---- 絵 ----
  let queued = false;
  const redraw = () => { if (!queued) { queued = true; requestAnimationFrame(() => { queued = false; render(); }); } };
  function render() {
    const V = VIEWS[S.view], [sx, sy, sw, sh] = V.crop, cv = $('cv'), ov = $('ov');
    try {
      const src = DP.toCanvas(drawGirl(S.hair, S.outfit, S.face, S.pose));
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
      c.innerHTML = `<title>${pstr(p)}</title>`; c._p = p; c._t = frameOf(S.sel); hs.append(c); c.addEventListener('pointerdown', e => dragStart(e, c));
    });
    placeHandles();
  }
  function placeHandles() { $('hs').childNodes.forEach(c => { c._t = frameOf(S.sel); const [x, y] = toScr(c._t, get(ROOTS, c._p)); c.setAttribute('cx', x); c.setAttribute('cy', y); }); }
  let drag = null;
  function dragStart(e, c) { e.preventDefault(); snap(); drag = c; c.setPointerCapture(e.pointerId); c.onpointermove = dragMove; c.onpointerup = () => { drag = null; c.onpointermove = null; }; }
  function dragMove(e) {
    if (!drag) return;
    const ov = $('ov'), pt = ov.createSVGPoint(); pt.x = e.clientX; pt.y = e.clientY;
    const q = pt.matrixTransform(ov.getScreenCTM().inverse()), st = e.shiftKey ? 0.5 : 0.1, r = v => Math.round(v / st) * st;
    const [qx, qy] = fromScr(drag._t, [q.x, q.y]), v = [+r(qx).toFixed(1), +r(qy).toFixed(1)]; put(ROOTS, drag._p, v);
    $('status').textContent = `${pstr(drag._p)} = [${v[0]}, ${v[1]}]`; redraw();
  }

  // ---- 数値スライダー ----
  function buildSliders() {
    const box = $('sliders'); box.innerHTML = '';
    parts[S.sel].nums.forEach(p => {
      const isK = p[p.length - 1] === 'k', v0 = get(ORIGO, p), span = isK ? 0.6 : Math.max(3, Math.abs(v0) * 0.4), st = isK ? 0.01 : 0.1, row = document.createElement('div'); row.className = 'sl';
      row.innerHTML = `<label>${pstr(p.slice(2)).replace(/^\./, '')}</label><input type="range" min="${(v0 - span).toFixed(2)}" max="${(v0 + span).toFixed(2)}" step="${st}" value="${get(ROOTS, p)}"><span class="v">${get(ROOTS, p)}</span>`;
      const inp = row.querySelector('input'); inp.addEventListener('pointerdown', snap); inp.addEventListener('keydown', snap);
      inp.addEventListener('input', () => { put(ROOTS, p, +inp.value); row.querySelector('.v').textContent = (+inp.value).toFixed(isK ? 2 : 1); redraw(); });
      box.append(row);
    });
  }

  // ---- 出力(変更した値) ----
  function updateOut() {
    const lines = [];
    const changed = key => { const [r, k] = pk(key); return JSON.stringify(ROOTS[r][k]) !== JSON.stringify(ORIGO[r][k]); };
    keys.forEach(key => { if (changed(key)) { const [r, k] = pk(key); lines.push(`${r}.${k} = ${JSON.stringify(ROOTS[r][k])};`); } });
    $('out').value = lines.length ? lines.join('\n') : '(まだ変更なし)';
    document.querySelectorAll('#parts button').forEach(b => b.classList.toggle('changed', changed(b.dataset.k)));
  }

  // ---- 画面の部品 ----
  function group(label, key, opts) {
    const g = document.createElement('div'); g.className = 'grp'; g.innerHTML = `<b>${label}</b>`;
    opts.forEach(([v, name]) => { const b = document.createElement('button'); b.textContent = name; b.className = S[key] === v ? 'on' : '';
      b.onclick = () => { S[key] = v; build(); if (key === 'view' || key === 'pose') buildHandles(); render(); }; g.append(b); });
    return g;
  }
  function build() {
    const bar = $('bar'); bar.innerHTML = '';
    bar.append(group('髪', 'hair', Object.entries(HAIRS).map(([k, v]) => [k, v.name])), group('服', 'outfit', Object.entries(OUTFITS).map(([k, v]) => [k, v.name])),
      group('表情', 'face', Object.entries(FACES).map(([k, v]) => [k, v.name])), group('ポーズ', 'pose', Object.entries(POSES).map(([k, v]) => [k, v.name])), group('見え方', 'view', Object.entries(VIEWS).map(([k, v]) => [k, v.name])),
      group('格子', 'grid', [[false, 'なし'], [true, 'あり']]));
    const ps = $('parts'); ps.innerHTML = '';
    keys.forEach(k => { const b = document.createElement('button'); b.dataset.k = k; b.textContent = label(k); b.className = S.sel === k ? 'on' : '';
      b.onclick = () => { S.sel = k; if (poseOf(k)) { S.pose = poseOf(k); S.view = 'full'; } build(); buildHandles(); buildSliders(); render(); }; ps.append(b); });
  }
  $('copy').onclick = () => navigator.clipboard.writeText($('out').value);
  const undo = () => { const s = hist.pop(); if (s) { apply(s); buildSliders(); render(); } };
  $('undo').onclick = undo;
  $('reset').onclick = () => { snap(); apply(ORIG); buildSliders(); render(); };
  document.addEventListener('keydown', e => { if ((e.metaKey || e.ctrlKey) && e.key === 'z') { e.preventDefault(); undo(); } });
  const css = document.createElement('style'); css.textContent = '#parts button.changed{border-color:#e08a2a;box-shadow:inset 0 -3px 0 #e08a2a}'; document.head.append(css);

  build(); buildHandles(); buildSliders(); render();
  window.__dotpEdit = { S, ROOTS, parts, hist };   // 動作確認用
})();
