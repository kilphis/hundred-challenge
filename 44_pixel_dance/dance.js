// dance.js — コマ番号 i から「ポーズ」(関節の座標)を作る。描くのは sprite.js の5つの関数のまま。
// コマの数字は defs.js の DANCE.frames。腕は角度、脚は「持ち上げ・開き」の量で書き、ここで座標に直す。

function dancePose(i, mirror = false) {
  const base = POSES.a, fr = DANCE.frames[i % DANCE.frames.length];
  const s = mirror ? -1 : 1;
  const side = k => fr[mirror ? k.replace(/L$/, '_').replace(/R$/, 'L').replace(/_$/, 'R') : k];
  const sx = fr.sx * s, dy = fr.dy;
  const off = q => ({ x: q.x + sx, y: q.y + dy });

  const arm = (k, sh) => {
    const [a1, a2] = side(k).map(a => a * Math.PI / 180);
    const out = k === 'L' ? -1 : 1;                     // 外向き
    const el = { x: sh.x + out * Math.sin(a1) * 6.2, y: sh.y + Math.cos(a1) * 6.2 };
    return [el, { x: el.x + out * Math.sin(a2) * 5, y: el.y + Math.cos(a2) * 5 }];
  };
  const leg = (k, hip, foot) => {                       // 足は床に置いたまま、体だけずれる
    const out = k === 'L' ? -1 : 1, [lift, open] = side('leg' + k);
    const ft = { x: foot.x + out * 3 * open, y: foot.y - 4 * lift };
    const kn = { x: (hip.x + ft.x) / 2 + out * (lift + dy + 0.5 * open),
                 y: hip.y + (ft.y - hip.y) * 0.55 - 2.5 * lift };
    return [kn, ft];
  };

  const p = {
    head: { x: base.head.x + sx, y: base.head.y + dy }, look: fr.look * s, mouth: fr.mouth,
    shL: off(base.shL), shR: off(base.shR),
    waist: { x: base.waist.x + sx, y: base.waist.y + dy, w: base.waist.w },
    hipL: off(base.hipL), hipR: off(base.hipR),
    sway: fr.sway * s, hairSway: fr.hair * s,
  };
  [p.elL, p.hdL] = arm('L', p.shL);
  [p.elR, p.hdR] = arm('R', p.shR);
  [p.knL, p.ftL] = leg('L', p.hipL, base.ftL);
  [p.knR, p.ftR] = leg('R', p.hipR, base.ftR);
  return p;
}
