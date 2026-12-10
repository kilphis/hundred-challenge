// 画面の操作と状態。隠す処理は fx.js、EXIF は exif.js。
const $ = (id) => document.getElementById(id);
const cv = $('cv'), ctx = cv.getContext('2d');
const MAX_SIDE = 4096;                 // iOS Safari の canvas の上限対策
const state = { src: null, w: 0, h: 0, rects: [], mode: 'fill', drag: null, name: 'photo', info: null };

const WARN = {
  fill: '',
  mosaic: 'モザイクは、粗さによっては元の形を推測されることがあります。人に見せる写真は「塗りつぶし」が安全です。',
  blur: 'ぼかしは、強くかけても文字や顔が復元されることがあります。人に見せる写真は「塗りつぶし」が安全です。',
};

async function load(file) {
  if (!file || !file.type.startsWith('image/')) return alert('画像ファイルを選んでください');
  let bmp;
  try { bmp = await createImageBitmap(file, { imageOrientation: 'from-image' }); }
  catch { return alert('この画像は読み込めませんでした(HEIC などは JPEG・PNG にしてから試してください)'); }
  let src = bmp, w = bmp.width, h = bmp.height;
  const k = Math.min(1, MAX_SIDE / Math.max(w, h));
  if (k < 1) {
    w = Math.round(w * k); h = Math.round(h * k);
    const c = document.createElement('canvas'); c.width = w; c.height = h;
    c.getContext('2d').drawImage(bmp, 0, 0, w, h);
    src = c;
  }
  const buf = await file.arrayBuffer();
  Object.assign(state, { src, w, h, rects: [], drag: null, name: file.name.replace(/\.[^.]+$/, '') || 'photo',
    info: file.type === 'image/jpeg' ? EXIF.parse(buf) : { found: false }, resized: k < 1 });
  cv.width = w; cv.height = h;
  document.body.classList.add('loaded');
  render(); renderInfo(); sync();
}

function render() {
  FX.draw(ctx, state.src, state.w, state.h, state.rects);
  if (state.drag) {
    const r = normRect(state.drag);
    ctx.save();
    ctx.lineWidth = Math.max(2, state.w / 400);
    ctx.setLineDash([ctx.lineWidth * 4, ctx.lineWidth * 3]);
    ctx.strokeStyle = '#fff'; ctx.strokeRect(r.x, r.y, r.w, r.h);
    ctx.strokeStyle = '#000'; ctx.lineDashOffset = ctx.lineWidth * 4; ctx.strokeRect(r.x, r.y, r.w, r.h);
    ctx.restore();
  }
}

function normRect(d) {
  const x = Math.max(0, Math.min(d.x0, d.x1)), y = Math.max(0, Math.min(d.y0, d.y1));
  const x2 = Math.min(state.w, Math.max(d.x0, d.x1)), y2 = Math.min(state.h, Math.max(d.y0, d.y1));
  return { x: Math.round(x), y: Math.round(y), w: Math.round(x2 - x), h: Math.round(y2 - y), mode: state.mode };
}

function pos(e) {
  const b = cv.getBoundingClientRect();
  return [(e.clientX - b.left) * state.w / b.width, (e.clientY - b.top) * state.h / b.height];
}
cv.addEventListener('pointerdown', (e) => {
  cv.setPointerCapture(e.pointerId);
  const [x, y] = pos(e);
  state.drag = { x0: x, y0: y, x1: x, y1: y };
});
cv.addEventListener('pointermove', (e) => {
  if (!state.drag) return;
  [state.drag.x1, state.drag.y1] = pos(e);
  render();
});
const endDrag = () => {
  if (!state.drag) return;
  const r = normRect(state.drag);
  const minPx = state.w * 0.01;
  if (r.w > minPx && r.h > minPx) state.rects.push(r);
  state.drag = null;
  render(); sync();
};
cv.addEventListener('pointerup', endDrag);
cv.addEventListener('pointercancel', () => { state.drag = null; render(); });

function sync() {
  $('undo').disabled = $('reset').disabled = state.rects.length === 0;
  $('count').textContent = state.rects.length ? `隠した場所: ${state.rects.length}` : '';
  $('warn').textContent = WARN[state.mode];
}

function renderInfo() {
  const i = state.info, el = $('info');
  const items = [];
  if (i && i.found) {
    if (i.gps) items.push(`<li class="loc">撮影した場所(緯度 ${i.gps.lat.toFixed(4)}, 経度 ${i.gps.lon.toFixed(4)})</li>`);
    if (i.date) items.push(`<li>撮影した日時(${i.date})</li>`);
    if (i.make || i.model) items.push(`<li>カメラ・スマホの機種(${[i.make, i.model].filter(Boolean).join(' ')})</li>`);
    if (i.software) items.push(`<li>編集に使ったソフト(${i.software})</li>`);
  }
  el.innerHTML = `<h2>この写真に入っていた付属情報</h2>` +
    (items.length ? `<ul>${items.join('')}</ul>` : '<div class="hint">読み取れる付属情報はありませんでした(JPEG 以外は読み取れません)。</div>') +
    `<div class="gone">保存すると、これらはすべて消えます。</div>` +
    (state.resized ? `<div class="hint">大きい写真なので、長い辺を ${MAX_SIDE}px に縮めています。</div>` : '');
}

$('modes').addEventListener('click', (e) => {
  const m = e.target.dataset.m; if (!m) return;
  state.mode = m;
  document.querySelectorAll('#modes button').forEach((b) => b.classList.toggle('on', b.dataset.m === m));
  sync();
});
$('undo').onclick = () => { state.rects.pop(); render(); sync(); };
$('reset').onclick = () => { state.rects = []; render(); sync(); };
$('other').onclick = () => { document.body.classList.remove('loaded'); state.src = null; };

async function exportBlob() {
  state.drag = null; render();            // 点線を入れずに描いた状態で書き出す
  const type = $('fmt').value;
  return new Promise((r) => cv.toBlob(r, type, 0.92));
}
const fileName = () => `${state.name}_かくした.${$('fmt').value === 'image/png' ? 'png' : 'jpg'}`;
$('save').onclick = async () => {
  const blob = await exportBlob();
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob); a.download = fileName();
  document.body.appendChild(a); a.click(); a.remove();
  setTimeout(() => URL.revokeObjectURL(a.href), 5000);
};
$('share').onclick = async () => {
  const blob = await exportBlob();
  const f = new File([blob], fileName(), { type: blob.type });
  if (navigator.canShare && navigator.canShare({ files: [f] })) try { await navigator.share({ files: [f] }); } catch {}
};
if (navigator.canShare && /iPhone|iPad|Android/.test(navigator.userAgent)) $('share').hidden = false;

$('pick').onclick = () => $('file').click();
$('file').onchange = (e) => { load(e.target.files[0]); e.target.value = ''; };
$('sample').onclick = async () => load(await makeSample());
addEventListener('dragover', (e) => { e.preventDefault(); document.body.classList.add('over'); });
addEventListener('dragleave', () => document.body.classList.remove('over'));
addEventListener('drop', (e) => { e.preventDefault(); document.body.classList.remove('over'); load(e.dataTransfer.files[0]); });
addEventListener('paste', (e) => { const f = [...(e.clipboardData?.files || [])][0]; if (f) load(f); });
