/* 切れ端の部品と見た目の表。数値・字体・色・案(A〜D)はここだけ見れば調整できる。
   look(style, 字, 版) は同じ引数なら必ず同じ見た目を返す(保存は「字と版」だけで足りる)。 */
const P = {};

/* 書き置きの API の場所。wrangler dev・workers.dev では同じオリジンの /api/。
   GitHub Pages の静的コピーでは Cloudflare の Worker を呼ぶ(Worker 側の CORS_ORIGINS に Pages を入れてある) */
P.WORKER = 'https://chosenjo.WORKERS_SUBDOMAIN.workers.dev';
P.API = location.hostname.endsWith('github.io') ? P.WORKER + '/api/' : '/api/';

P.mulberry = seed => () => {
  seed |= 0; seed = seed + 0x6D2B79F5 | 0;
  let t = Math.imul(seed ^ seed >>> 15, 1 | seed);
  t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
  return ((t ^ t >>> 14) >>> 0) / 4294967296;
};
P.hash = s => { let h = 2166136261; for (const c of String(s)) { h ^= c.codePointAt(0); h = Math.imul(h, 16777619); } return h >>> 0; };

P.FONTS = [
  { f: '"Shippori Mincho B1","Hiragino Mincho ProN","Yu Mincho",serif', w: 800 },
  { f: '"Dela Gothic One","Hiragino Kaku Gothic ProN","Yu Gothic",sans-serif', w: 400 },
  { f: '"Reggae One","Hiragino Mincho ProN",serif', w: 400 },
  { f: '"Zen Maru Gothic","Hiragino Maru Gothic ProN",sans-serif', w: 900 },
  { f: '"Kaisei Decol","Hiragino Mincho ProN",serif', w: 700 },
  { f: '"Yusei Magic","Hiragino Kaku Gothic ProN",sans-serif', w: 400 },
  { f: '"Rampart One","Hiragino Kaku Gothic ProN",sans-serif', w: 400 },
];
P.NEWS_BG = ['#d9d4c7', '#cfc9ba', '#e3dfd3', '#bdb8aa', '#e8e4da', '#c9c3b3'];
P.NEWS_INK = ['#111', '#181818', '#202020'];
P.COLORED = [{ bg: '#c8302a', ink: '#fff' }, { bg: '#1f4fd0', ink: '#fff' }, { bg: '#e8e03a', ink: '#111' },
  { bg: '#f0b6c8', ink: '#7a1236' }, { bg: '#2b2b2b', ink: '#eee' }, { bg: '#2a8f6a', ink: '#fff' }, { bg: '#f2f2f2', ink: '#b11' }];

/* 台紙(テンプレート)と切れ端の種類は別々に選ぶ。
   TEMPLATES = 背景と白紙・全体の傾き / CUTS = 切れ端の素材(新聞か白黒ブロックか)・ちぎれ・傾き・大きさの幅 */
P.TEMPLATES = {
  A: { name: '白紙(机の上)', bg: 'desk', paper: { inset: [5.5, 4.5], rot: -.8 } },
  B: { name: '渦', bg: 'spiral', paper: null, tilt: -4 },
};
P.CUTS = {
  A: { name: '新聞の切れ端', kind: 'news', torn: true, rotMax: 5, scale: [.85, 1.25] },
  B: { name: '白黒ブロック', kind: 'bw', torn: false, rotMax: 2.6, scale: [.85, 1.45] },
  H: { name: '手書き(自分で切った紙)', kind: 'hand', torn: false, rotMax: 3, scale: [1, 1] },   // 版 v は画像 id(文字列)
};
/* 手書きの画像 {画像id: dataURL}。読む側は描く前に P.useImgs(note.imgs) を呼ぶ */
P.imgs = {};
P.useImgs = o => { Object.assign(P.imgs, o || {}); return P.imgs; };

/* 1字の見た目を決める。返すのは: 字体・色・ちぎれ・傾き・大きさ倍率・紙面の残り */
P.look = (cutId, ch, v) => {
  const S = P.CUTS[cutId], R = P.mulberry(typeof v === 'string' ? P.hash(cutId + ch + v) : P.hash(cutId + ch) + v * 7919);
  const pick = a => a[Math.floor(R() * a.length)], rnd = (a, b) => a + R() * (b - a);
  if (S.kind === 'hand') return { c: { bg: '#fff', ink: '#111' }, font: P.FONTS[0], m: 1, rot: rnd(-S.rotMax, S.rotMax), clip: '', resid: null };
  let c;
  if (S.kind === 'bw') {
    const r = R();
    c = r < .46 ? { bg: '#101010', ink: '#f4f4f4' } : r < .88 ? { bg: '#f7f7f7', ink: '#101010' } : { bg: '#d4161c', ink: '#fff' };
  } else c = R() < .78 ? { bg: pick(P.NEWS_BG), ink: pick(P.NEWS_INK) } : pick(P.COLORED);
  const font = pick(P.FONTS), m = rnd(S.scale[0], S.scale[1]), rot = rnd(-S.rotMax, S.rotMax);
  let clip = '';
  if (S.torn) {
    const j = () => R() * 4.5, pts = [];
    for (let i = 0; i <= 4; i++) pts.push([i * 25, j()]);
    pts.push([100 - j(), 30 + R() * 10], [100 - j(), 62 + R() * 10]);
    for (let i = 4; i >= 0; i--) pts.push([i * 25, 100 - j()]);
    pts.push([j(), 62 + R() * 10], [j(), 30 + R() * 10]);
    clip = 'polygon(' + pts.map(p => p[0].toFixed(1) + '% ' + p[1].toFixed(1) + '%').join(',') + ')';
  }
  const resid = S.kind === 'news' && R() < .45 ? { top: R() < .5, off: rnd(0, 4) } : null;
  return { c, font, m, rot, clip, resid };
};

/* 切れ端の要素を作る。位置・大きさ(font-size)は呼ぶ側が決める */
P.el = (cutId, ch, v) => {
  const S = P.CUTS[cutId], lk = P.look(cutId, ch, v);
  const pc = document.createElement('span'), i = document.createElement('i');
  if (S.kind === 'hand') {   // 手書き: v が画像 id。高さは文字の切れ端(1.3em)にそろえる
    pc.className = 'pc hand';
    i.style.cssText = 'display:block;height:1.3em;padding:0;line-height:0;background:#fff';
    const im = document.createElement('img'); im.src = P.imgs[v] || 'data:image/gif;base64,R0lGODlhAQABAAAAACw=';
    im.draggable = false; im.style.cssText = 'display:block;height:100%;width:auto;pointer-events:none;-webkit-user-drag:none';
    i.appendChild(im); pc.appendChild(i); return { pc, lk };
  }
  pc.className = 'pc ' + (S.kind === 'news' ? 'news' : 'flat');
  i.textContent = ch;
  i.style.cssText = `background-color:${lk.c.bg};color:${lk.c.ink};font-family:${lk.font.f};font-weight:${lk.font.w};font-size:${lk.m}em;` +
    (lk.clip ? `clip-path:${lk.clip};` : '');
  if (lk.resid) {
    const r = document.createElement('span'); r.className = 'resid';
    r.style[lk.resid.top ? 'top' : 'bottom'] = lk.resid.off + '%'; i.appendChild(r);
  }
  pc.appendChild(i);
  return { pc, lk };
};

/* 背景(机 or 渦)と白紙を box に敷く */
P.spiral = seed => {
  const R = P.mulberry(seed), cx = 50 + (R() - .5) * 30, cy = 31 + (R() - .5) * 14, pitch = 10, k = pitch / (2 * Math.PI);
  let d = '';
  for (let t = 0; t <= Math.PI * 20; t += .12) d += (t === 0 ? 'M' : 'L') + (cx + k * t * Math.cos(t)).toFixed(2) + ' ' + (cy + k * t * Math.sin(t)).toFixed(2);
  return `<svg class="bg" viewBox="0 0 100 62.5" preserveAspectRatio="xMidYMid slice" style="transform:scaleX(${R() < .5 ? 1 : -1})">
    <rect width="100" height="62.5" fill="#0c0c0c"/><path d="${d}" fill="none" stroke="#d3171d" stroke-width="${pitch / 2}"/></svg>
    <div class="vig"></div>`;
};
P.stage = (box, tplId, seed) => {
  const S = P.TEMPLATES[tplId];
  box.innerHTML = S.bg === 'desk' ? '<div class="desk"></div>' : P.spiral(seed);
  if (S.paper) {
    const p = document.createElement('div'); p.className = 'paper';
    p.style.cssText = `left:${S.paper.inset[1]}%;right:${S.paper.inset[1]}%;top:${S.paper.inset[0]}%;bottom:${S.paper.inset[0]}%;transform:rotate(${S.paper.rot}deg)`;
    box.appendChild(p);
  }
};
P.layerRot = tplId => { const S = P.TEMPLATES[tplId]; return S.paper ? S.paper.rot : (S.tilt || 0); };
