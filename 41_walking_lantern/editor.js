// 脚の手直し(E キーで開く)。脚を選び、横から見た図の点をドラッグしてしならせ方を、つまみで節の間ごとの太さと脈の付き方を変える。
// 変えた形はこのブラウザに自動で残る。「legs.js に保存」でファイルに書き戻すと、次からはそれが初期値になる。
(function () {
  const D = window.DEFS, PR = D.legPresets, KEY = 'day41.legShapes';
  const clone = o => JSON.parse(JSON.stringify(o));
  const r3 = x => Math.round(x * 1000) / 1000;
  const clamp = (x, a, b) => Math.min(b, Math.max(a, x));
  const fill = s => { s.femur = s.femur || []; s.tibia = s.tibia || []; s.vein = Object.assign({}, PR.vein['枝分かれ'], s.vein); s.thick = Object.assign({ femur: 1, tibia: 1 }, s.thick); return s; };

  // ファイル(legs.js)の形と、このブラウザに残した形。ファイルが書き換わっていたらファイルを優先する
  let fileShapes = clone(window.LEG_SHAPES).map(fill), fileJSON = JSON.stringify(fileShapes);
  let shapes = clone(fileShapes);
  try {
    const s = JSON.parse(localStorage.getItem(KEY) || 'null');
    if (s && s.base === fileJSON && Array.isArray(s.legs) && s.legs.length === shapes.length) shapes = s.legs.map(fill);
  } catch (e) { }

  let A = null, sel = 0, open = false, ring = null, fileHandle = null, stale = false;
  const $ = id => document.getElementById(id);
  const E = { get shapes() { return shapes; }, init, frame, onModel };
  window.EDITOR = E;

  function saveLocal() {
    try { localStorage.setItem(KEY, JSON.stringify({ base: fileJSON, legs: shapes })); } catch (e) { }
    say(JSON.stringify(shapes) === fileJSON ? 'legs.js と同じ形です' : '変更はこのブラウザに残っています(legs.js にはまだ書いていません)');
  }
  const say = t => { const s = $('ed-status'); if (s) s.textContent = t; };

  // --- 曲げの色(bend.js)との順番: 脚を作り直す前に色を外し、作り直したら曲げを作り直す ---
  function bendOff() { if (stale) return false; const on = A.bend.on; if (on) A.bend.setOn(false); return on; }
  function bendBack(on) { A.refreshBend(on); stale = false; }

  function commitCurve() { const on = bendOff(); CURVE.curveLeg(A.model, sel, shapes[sel]); bendBack(on); saveLocal(); draw(); }
  let qc = 0;
  function queueCurve() { if (!qc) qc = requestAnimationFrame(() => { qc = 0; CURVE.curveLeg(A.model, sel, shapes[sel]); draw(); }); }
  function rebuildVein(preview) {
    const on = bendOff();
    if (!A.model.userData.rebuildLeg(sel, shapes[sel].vein, preview)) { if (on) A.bend.setOn(true); return; }
    CURVE.curveLeg(A.model, sel, shapes[sel]);
    if (preview && !on) stale = true; else bendBack(on);
  }
  let qv = 0;
  function queueVein() { if (!qv) qv = requestAnimationFrame(() => { qv = 0; rebuildVein(true); }); }
  // 太さ(節の間ごと)。preview = つまみを動かしている間(曲げの計算は離したときに作り直す)
  function applyThick(preview) {
    const on = bendOff();
    A.model.userData.setThick(sel, shapes[sel].thick);
    CURVE.curveLeg(A.model, sel, shapes[sel]);
    if (preview && !on) stale = true; else bendBack(on);
    draw();
  }
  let qt = 0;
  function queueThick() { if (!qt) qt = requestAnimationFrame(() => { qt = 0; applyThick(true); }); }

  // --- 画面 ---
  function build() {
    const P = $('editor');
    const btn = (id, t) => `<button data-k="${id}">${t}</button>`;
    P.innerHTML = `
      <h2>脚の手直し <span class="mute">E で閉じる</span></h2>
      <div class="btns legs" id="ed-legs">${[0, 1, 2, 3, 4, 5].map(i => btn(i, i + 1)).join('')}</div>
      <p class="note">3D の脚をクリックしても選べる(青い輪の脚)</p>
      <h3>しなり(横から見た脚。左が胴体)</h3>
      <div class="btns" id="ed-cpre">${Object.keys(PR.curve).map(k => btn(k, k)).join('')}</div>
      <canvas id="ed-cv"></canvas>
      <p class="note">点をドラッグ ・ 骨の上をダブルクリックで点を足す ・ 点をダブルクリックで消す</p>
      <h3>太さ(節の間ごと。1 = 元の太さ)</h3>
      <div id="ed-thick">
        ${D.thickSliders.map(([k, name, lo, hi, st]) => `<label class="sl">${name}<input type="range" data-k="${k}" min="${lo}" max="${hi}" step="${st}"><output id="ed-t-${k}"></output></label>`).join('')}
      </div>
      <h3>脈の付き方</h3>
      <div id="ed-vein">
        <div class="btns" id="ed-vpre">${Object.keys(PR.vein).map(k => btn(k, k)).join('')}</div>
        <div class="btns" id="ed-dir">${btn('0', '付け根から分かれる')}${btn('1', '足先から分かれる')}</div>
        ${D.veinSliders.map(([k, name, lo, hi, st]) => `<label class="sl">${name}<input type="range" data-k="${k}" min="${lo}" max="${hi}" step="${st}"><output id="ed-o-${k}"></output></label>`).join('')}
      </div>
      <p class="note" id="ed-novein">脈のつまみは脚の種類が vein のときだけ使える(V で切替)</p>
      <div class="btns" id="ed-act">${btn('one', 'この脚を戻す')}${btn('all', '全部戻す')}${btn('save', 'legs.js に保存')}</div>
      <p class="note" id="ed-status"></p>`;
    const on = (id, f) => $(id).addEventListener('click', e => { const k = e.target.dataset && e.target.dataset.k; if (k !== undefined) { e.target.blur(); f(k); } });
    on('ed-legs', k => select(Number(k)));
    on('ed-cpre', k => { Object.assign(shapes[sel], clone(PR.curve[k])); commitCurve(); });
    on('ed-vpre', k => { shapes[sel].vein = Object.assign(clone(PR.vein[k]), { seed: shapes[sel].vein.seed }); syncVein(); rebuildVein(false); saveLocal(); });
    on('ed-dir', k => { shapes[sel].vein.fromFoot = k === '1'; syncVein(); rebuildVein(false); saveLocal(); });
    on('ed-act', k => {
      if (k === 'one') { shapes[sel] = clone(fileShapes[sel]); syncVein(); syncThick(); applyThick(false); rebuildVein(false); commitCurve(); }
      if (k === 'all') { shapes = clone(fileShapes); A.reload(); saveLocal(); }
      if (k === 'save') saveFile();
    });
    $('ed-vein').querySelectorAll('input').forEach(inp => {
      const k = inp.dataset.k;
      inp.addEventListener('input', () => {
        shapes[sel].vein[k] = Number(inp.value); outVal(k);
        if (k === 'glow') A.model.userData.setGlow(sel, shapes[sel].vein.glow); else queueVein();
      });
      inp.addEventListener('change', () => { if (k !== 'glow') rebuildVein(false); saveLocal(); });
      inp.addEventListener('pointerup', () => inp.blur());   // Space(止める)などのキーを画面へ戻す
    });
    $('ed-thick').querySelectorAll('input').forEach(inp => {
      const k = inp.dataset.k;
      inp.addEventListener('input', () => { shapes[sel].thick[k] = Number(inp.value); thickVal(k); queueThick(); });
      inp.addEventListener('change', () => { applyThick(false); saveLocal(); });
      inp.addEventListener('pointerup', () => inp.blur());
    });
    initCanvas();
  }
  function thickVal(k) { $('ed-t-' + k).textContent = shapes[sel].thick[k].toFixed(2); }
  function syncThick() { $('ed-thick').querySelectorAll('input').forEach(inp => { inp.value = shapes[sel].thick[inp.dataset.k]; thickVal(inp.dataset.k); }); }
  function outVal(k) { const v = shapes[sel].vein[k], st = D.veinSliders.find(s => s[0] === k)[4]; $('ed-o-' + k).textContent = st >= 1 ? v : v.toFixed(2); }
  function syncVein() {
    const v = shapes[sel].vein;
    $('ed-vein').querySelectorAll('input').forEach(inp => { inp.value = v[inp.dataset.k]; outVal(inp.dataset.k); });
    $('ed-dir').querySelectorAll('button').forEach(b => b.classList.toggle('on', (b.dataset.k === '1') === !!v.fromFoot));
  }
  function select(i) {
    sel = i;
    $('ed-legs').querySelectorAll('button').forEach(b => b.classList.toggle('on', Number(b.dataset.k) === i));
    syncVein(); syncThick(); draw();
  }
  function onModel() {
    stale = false;
    if (!open) return;
    const vein = A.model.userData.info.legStyle === 'vein';
    $('ed-vein').style.display = vein ? '' : 'none'; $('ed-novein').style.display = vein ? 'none' : '';
    draw();
  }
  function toggle() {
    open = !open; $('editor').hidden = !open; ring.visible = open;
    if (open) { $('editor').style.top = ($('help').getBoundingClientRect().bottom + 10) + 'px'; select(sel); onModel(); saveLocal(); }
  }

  // --- 横から見た脚の図。座標は (水平の外向き Z, 高さ Y) [cm] ---
  let cv, cx, view, drag = null, hover = null;
  const CW = 292, CH = 330;
  function bones() {
    const I = A.model.userData.info, P = I.pose;
    return [['femur', P.hip, P.knee, I.rFem], ['tibia', P.knee, P.foot, I.rTib]].map(([key, a, b, r]) => {
      const dx = b[0] - a[0], dy = b[1] - a[1], L = Math.hypot(dx, dy), d = [dx / L, dy / L];
      return { key, A: a, B: b, r, L, d, n: [-d[1], d[0]] };   // n = 骨のローカル +y(骨の向きを左へ90°)
    });
  }
  const at = (b, u, a) => [b.A[0] + (u * b.d[0] + a * b.n[0]) * b.L, b.A[1] + (u * b.d[1] + a * b.n[1]) * b.L];
  const scr = p => [view.ox + (p[0] - view.z0) * view.s, view.oy + (view.y1 - p[1]) * view.s];
  const world = (x, y) => [view.z0 + (x - view.ox) / view.s, view.y1 - (y - view.oy) / view.s];
  function initCanvas() {
    cv = $('ed-cv'); const dpr = Math.min(2, devicePixelRatio || 1);
    cv.width = CW * dpr; cv.height = CH * dpr; cv.style.width = CW + 'px'; cv.style.height = CH + 'px';
    cx = cv.getContext('2d'); cx.setTransform(dpr, 0, 0, dpr, 0, 0);
    const loc = e => { const r = cv.getBoundingClientRect(); return [e.clientX - r.left, e.clientY - r.top]; };
    cv.addEventListener('pointerdown', e => {
      const [x, y] = loc(e), h = pick(x, y); if (!h) return;
      const p = shapes[sel][h.b.key][h.k], w = world(x, y), q = at(h.b, p[0], p[1]);
      drag = Object.assign(h, { off: [q[0] - w[0], q[1] - w[1]] });   // つかんだ位置と点の中心のずれ(点が跳ばないように)
      cv.setPointerCapture(e.pointerId); cv.style.cursor = 'grabbing';
    });
    cv.addEventListener('pointermove', e => {
      const [x, y] = loc(e);
      if (!drag) { hover = pick(x, y); cv.style.cursor = hover ? 'grab' : 'default'; draw(); return; }
      const b = drag.b, pts = shapes[sel][b.key], w0 = world(x, y), w = [w0[0] + drag.off[0], w0[1] + drag.off[1]], k = drag.k;
      const u = ((w[0] - b.A[0]) * b.d[0] + (w[1] - b.A[1]) * b.d[1]) / b.L, a = ((w[0] - b.A[0]) * b.n[0] + (w[1] - b.A[1]) * b.n[1]) / b.L;
      const lo = k > 0 ? pts[k - 1][0] + 0.03 : 0.04, hi = k < pts.length - 1 ? pts[k + 1][0] - 0.03 : 0.96;
      pts[k] = [r3(lo < hi ? clamp(u, lo, hi) : (lo + hi) / 2), r3(clamp(a, -0.35, 0.35))];
      queueCurve();
    });
    const up = () => { if (drag) { drag = null; cv.style.cursor = 'grab'; commitCurve(); } };
    cv.addEventListener('pointerup', up); cv.addEventListener('pointercancel', up);
    cv.addEventListener('dblclick', e => {
      const [x, y] = loc(e), h = pick(x, y);
      if (h) { shapes[sel][h.b.key].splice(h.k, 1); commitCurve(); return; }
      let best = null;   // いちばん近い骨の上に、マウスの位置で点を足す
      for (const b of bones()) {
        const f = CURVE.spline(shapes[sel][b.key]);
        for (let u = 0.04; u <= 0.96; u += 0.01) {
          const s = scr(at(b, u, f(u))), dd = Math.hypot(s[0] - x, s[1] - y);
          if (dd < 26 && (!best || dd < best.dd)) best = { b, u, dd };
        }
      }
      if (!best) return;
      const w = world(x, y), b = best.b, a = ((w[0] - b.A[0]) * b.n[0] + (w[1] - b.A[1]) * b.n[1]) / b.L;
      const pts = shapes[sel][b.key]; pts.push([r3(best.u), r3(clamp(a, -0.35, 0.35))]); pts.sort((p, q) => p[0] - q[0]);
      commitCurve();
    });
  }
  function pick(x, y) {
    for (const b of bones()) {
      const pts = shapes[sel][b.key];
      for (let k = 0; k < pts.length; k++) { const s = scr(at(b, pts[k][0], pts[k][1])); if (Math.hypot(s[0] - x, s[1] - y) < 11) return { b, k }; }
    }
    return null;
  }
  function draw() {
    if (!open || !cv) return;
    const P = A.model.userData.info.pose, Zs = [P.hip[0], P.knee[0], P.foot[0]];
    const z0 = Math.min(...Zs) - 130, z1 = Math.max(...Zs) + 130, y0 = -40, y1 = P.knee[1] + 110;
    const s = Math.min(CW / (z1 - z0), CH / (y1 - y0));
    view = { z0, y1, s, ox: (CW - (z1 - z0) * s) / 2, oy: (CH - (y1 - y0) * s) / 2 };
    cx.clearRect(0, 0, CW, CH);
    cx.fillStyle = 'rgba(255,255,255,0.04)'; cx.fillRect(0, 0, CW, CH);
    const g = scr([0, 0]); cx.strokeStyle = 'rgba(255,255,255,0.25)'; cx.lineWidth = 1; cx.beginPath(); cx.moveTo(0, g[1]); cx.lineTo(CW, g[1]); cx.stroke();
    for (const b of bones()) {
      const f = CURVE.spline(shapes[sel][b.key]), N = 80, left = [], right = [], mid = [];
      for (let k = 0; k <= N; k++) {
        const u = k / N, c = at(b, u, f(u)), c2 = at(b, Math.min(1, u + 0.01), f(Math.min(1, u + 0.01))), c1 = at(b, Math.max(0, u - 0.01), f(Math.max(0, u - 0.01)));
        const tx = c2[0] - c1[0], ty = c2[1] - c1[1], tl = Math.hypot(tx, ty) || 1, r = b.r(u * b.L) * shapes[sel].thick[b.key];
        left.push(scr([c[0] - ty / tl * r, c[1] + tx / tl * r])); right.push(scr([c[0] + ty / tl * r, c[1] - tx / tl * r])); mid.push(scr(c));
      }
      cx.fillStyle = 'rgba(236,232,224,0.16)'; cx.beginPath(); left.forEach((p, k) => k ? cx.lineTo(...p) : cx.moveTo(...p)); right.reverse().forEach(p => cx.lineTo(...p)); cx.closePath(); cx.fill();
      cx.setLineDash([4, 4]); cx.strokeStyle = 'rgba(255,255,255,0.3)'; cx.beginPath(); cx.moveTo(...scr(b.A)); cx.lineTo(...scr(b.B)); cx.stroke(); cx.setLineDash([]);
      cx.strokeStyle = '#e8aa50'; cx.lineWidth = 2; cx.beginPath(); mid.forEach((p, k) => k ? cx.lineTo(...p) : cx.moveTo(...p)); cx.stroke(); cx.lineWidth = 1;
      shapes[sel][b.key].forEach((p, k) => {
        const q = scr(at(b, p[0], p[1])), hot = (hover && hover.b.key === b.key && hover.k === k) || (drag && drag.b.key === b.key && drag.k === k);
        cx.fillStyle = hot ? '#fff' : '#e8aa50'; cx.beginPath(); cx.arc(q[0], q[1], hot ? 8 : 6, 0, 2 * Math.PI); cx.fill();
      });
    }
    cx.fillStyle = '#a7a299'; for (const p of [P.hip, P.knee, P.foot]) { const q = scr(p); cx.beginPath(); cx.arc(q[0], q[1], 4, 0, 2 * Math.PI); cx.fill(); }
    cx.font = '11px sans-serif'; cx.fillText('付け根', scr(P.hip)[0] - 44, scr(P.hip)[1] + 4); cx.fillText('膝', scr(P.knee)[0] + 8, scr(P.knee)[1] - 6); cx.fillText('足先', scr(P.foot)[0] + 8, scr(P.foot)[1] - 6);
    cx.fillText(`脚 ${sel + 1}`, 8, 16);
  }

  // --- legs.js に書き戻す(Chrome はファイルを選んで上書き。ほかはダウンロード) ---
  function fileText() {
    return '// 脚ごとの形(0〜5 番 = 付け根の角度 30°+60°×番号)。E キーの手直しパネルの「legs.js に保存」がこのファイルを書き直す。\n' +
      '// femur / tibia = 骨のしなり [u, a](意味は defs.js の legPresets)。vein = 脈の付き方(つまみは defs.js の veinSliders)。thick = 節の間ごとの太さ(1 = 元の太さ)\n' +
      'window.LEG_SHAPES = [\n' + shapes.map(s => '  ' + JSON.stringify(s)).join(',\n') + '\n];\n';
  }
  async function saveFile() {
    const text = fileText();
    try {
      if (window.showSaveFilePicker) {
        if (!fileHandle) fileHandle = await window.showSaveFilePicker({ suggestedName: 'legs.js', types: [{ description: 'JavaScript', accept: { 'text/javascript': ['.js'] } }] });
        const w = await fileHandle.createWritable(); await w.write(text); await w.close();
        fileShapes = clone(shapes); fileJSON = JSON.stringify(fileShapes); saveLocal();
        say(`${fileHandle.name} に保存しました(このフォルダの legs.js を選んでいれば、次から初期値になります)`);
      } else {
        const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([text], { type: 'text/javascript' })); a.download = 'legs.js'; a.click();
        say('legs.js をダウンロードしました。41_walking_lantern/legs.js と入れ替えると初期値になります');
      }
    } catch (e) { if (e.name !== 'AbortError') say('保存できませんでした: ' + e.message); }
  }

  // --- 3D の脚をクリックして選ぶ / 選んだ脚の足元に輪 ---
  function init(app) {
    A = app; build();
    ring = new THREE.Mesh(new THREE.RingGeometry(62, 80, 48), new THREE.MeshBasicMaterial({ color: 0x7fc8ff, depthTest: false, transparent: true, opacity: 0.9, side: THREE.DoubleSide }));
    ring.rotation.x = -Math.PI / 2; ring.renderOrder = 11; ring.visible = false; A.scene.add(ring);
    const ray = new THREE.Raycaster(), mv = new THREE.Vector2(), el = A.renderer.domElement; let down = null;
    el.addEventListener('pointerdown', e => { down = [e.clientX, e.clientY]; });
    el.addEventListener('pointerup', e => {
      if (!open || !down || Math.hypot(e.clientX - down[0], e.clientY - down[1]) > 5) return;
      const r = el.getBoundingClientRect();
      mv.set((e.clientX - r.left) / r.width * 2 - 1, -(e.clientY - r.top) / r.height * 2 + 1); ray.setFromCamera(mv, A.camera);
      const ms = []; A.model.traverse(o => { if (o.isMesh && o.userData.seg) ms.push(o); });
      const hit = ray.intersectObjects(ms, false)[0]; if (hit) select(hit.object.userData.leg);
    });
    addEventListener('keydown', e => { if ((e.key === 'e' || e.key === 'E') && !(e.target instanceof HTMLInputElement)) toggle(); });
  }
  function frame() { if (open && A.walker) { const f = A.walker.legs[sel].foot; ring.position.set(f.x, 3, f.z); } }
})();
