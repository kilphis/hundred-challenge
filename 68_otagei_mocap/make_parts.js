// day44 の描画関数でキャラを部品に切り分けて parts.json に書く。使い方: node make_parts.js
// 画素は [x, y(下向き), 色]。原点は部品の付け根。部品の切り方は mockups.html と同じ。
const fs = require('fs'), vm = require('vm'), path = require('path');
for (const f of ['defs.js', 'sprite.js'])
  vm.runInThisContext(fs.readFileSync(path.join(__dirname, '../44_pixel_dance', f), 'utf8'), { filename: f });

vm.runInThisContext(`
function spritePart(ch, on, pivot, turned) {
  const far = (x, y) => ({ x, y });
  const rest = { ...POSES.a, ...(turned ? { yaw: 180, headYaw: 180 } : {}), head: { x: 24, y: 11 }, chest: { x: 24, y: 22, w: 5 }, waist: { x: 24, y: 29, w: 4 },
    shL: far(-100, 22), elL: far(-100, 28), hdL: far(-100, 33), shR: far(148, 22), elR: far(148, 28), hdR: far(148, 33) };
  const col = makeSprite(ch, rest, { on, shade: false, outline: false });
  const part = makeSprite(ch, rest, { on, shade: false, outline: false, view: 'part' });
  const out = [];
  for (let i = 0; i < 48 * 48; i++) {
    const rgb = a => (a[i * 4] << 16) | (a[i * 4 + 1] << 8) | a[i * 4 + 2];
    if (col[i * 4 + 3]) out.push([i % 48 + 0.5 - pivot[0], Math.floor(i / 48) + 0.5 - pivot[1], rgb(col),
                                  rgb(part) === PART_COLORS[PART.hair]]);
  }
  return out;
}
function limb(len, r, colorAt, end) {
  const out = [];
  for (let y = -2; y <= len + 2; y++) for (let x = -3; x <= 2; x++) {
    const px = x + 0.5, py = y + 0.5, t = Math.max(0, Math.min(len, py));
    if (end && (px / end.rx) ** 2 + ((py - len - 0.5) / end.ry) ** 2 <= 1) out.push([px, py, end.c]);
    else if (Math.hypot(px, py - t) <= r) out.push([px, py, colorAt(py)]);
  }
  return out;
}
function makeParts(ch, turned) {
  const c = ch.pal, short = ch.sleeves === 'short';
  const head = spritePart(ch, [0, 0, 0, 1, 1], [24, 22], turned);
  const back = v => v[3] && v[1] > -4;          // 首より下に垂れる髪は、体の後ろの別の紙にする
  const trim = list => list.map(v => v.slice(0, 3));
  return {
    hairback: trim(head.filter(back)),
    head: trim(head.filter(v => !back(v))),
    torso: trim(spritePart(ch, [0, 0, 1, 0, 0], [24, 29], turned).filter(v => v[1] > -8.5)),
    skirt: trim(spritePart(ch, [0, 1, 0, 0, 0], [24, 29], turned)),
    upper: limb(6.2, 1.8, y => (short && y > 3.4 ? c.skin : c.sleeve)),
    fore: limb(5, 1.5, () => (short ? c.skin : c.sleeve), { rx: 1.6, ry: 1.7, c: c.skin }),
    thigh: limb(6, 1.7, () => (ch.legwear === 'tights' ? c.legs : c.skin)),
    shin: limb(5, 1.6, () => c.legs, { rx: 2.2, ry: 1.4, c: c.shoes }),
  };
}
`);
const out = vm.runInThisContext(`JSON.stringify((() => {
  // 背中側(A_back, B_back)は、頭・後ろ髪・胴・スカートだけ。手足は前と同じ
  const o = { A: makeParts(CHARS.A), B: makeParts(CHARS.B), A_back: makeParts(CHARS.A, true), B_back: makeParts(CHARS.B, true) };
  for (const k of ['A_back', 'B_back']) for (const n of ['upper', 'fore', 'thigh', 'shin']) delete o[k][n];
  return o;
})())`);
fs.writeFileSync(path.join(__dirname, 'parts.json'), out);
console.log('parts.json', out.length, 'bytes');
