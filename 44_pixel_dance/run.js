// run.js — 走りのコマ i と体の向き yaw(度)から「ポーズ」を作る。描くのは sprite.js の5つの関数のまま。
// 関節は3次元(横 u・縦 y・前 f)で決め、yaw で縦軸まわりに回して画面に写す。
//   yaw: 0 = こちら向き(↓)、90 = 右向き(→)、180 = 向こう向き(↑)、-90 = 左向き(←)
//   画面 x = 24 + u·cos + f·sin、手前への奥行き d = -u·sin + f·cos(Zバッファの前後に使う)
// head: 顔の回し方 'turn'(体と同じだけ)/ 'soft'(斜めでは顔が正面寄り)/ 'four'(絵は4方向だけ)
const RUN_TILT = 0.3;    // 少し上から見下ろす: 手前の点ほど画面の下へ
const DIRS = [           // 8方向: 矢印・yaw・移動ベクトル
  { k: '↓', yaw: 0, v: [0, 1] },     { k: '↘', yaw: 45, v: [1, 1] },   { k: '→', yaw: 90, v: [1, 0] },
  { k: '↗', yaw: 135, v: [1, -1] },  { k: '↑', yaw: 180, v: [0, -1] }, { k: '↖', yaw: -135, v: [-1, -1] },
  { k: '←', yaw: -90, v: [-1, 0] },  { k: '↙', yaw: -45, v: [-1, 1] },
];

function headYawOf(yaw, head) {
  let h = head === 'soft' ? Math.sign(yaw) * 90 * (1 - Math.cos(yaw * Math.PI / 180)) : yaw;
  // 横向き(真横〜斜め前)は顔を35度までしか回さない = 奥の目も細く見える
  if (Math.abs(h) > 35 && Math.abs(h) <= 90) h = Math.sign(h) * 35;
  return h;
}
const snap4 = yaw => yaw === 0 || Math.abs(yaw) === 180 ? yaw : Math.sign(yaw) * 90;   // 斜めは横向きの絵

function runPose(i, yaw, head = 'turn') {
  if (head === 'four') yaw = snap4(yaw);
  const fr = RUN.frames[i % RUN.frames.length], R = Math.PI / 180;
  const c = Math.cos(yaw * R), s = Math.sin(yaw * R), dy = fr.dy, lean = 8;   // 前傾: 頭ほど前へ出る(lean×高さの割合)
  const P = (u, y, f) => { const d = -u * s + f * c; return { x: 24 + u * c + f * s, y: y + d * RUN_TILT, d }; };
  // 付け根(u0,y0,f0) → 中間 → 先。a1 は1本目の角度、a2 は2本目の角度(どちらも 0=真下、+=前)
  const limb = ([u0, u1, u2], y0, f0, a1, a2, l1, l2) => {
    const y1 = y0 + Math.cos(a1 * R) * l1, f1 = f0 + Math.sin(a1 * R) * l1;
    const y2 = y1 + Math.cos(a2 * R) * l2, f2 = f1 + Math.sin(a2 * R) * l2;
    return [P(u0, y0, f0), P(u1, y1, f1), P(u2, y2, f2)];
  };
  const leg = (sd, [a, b]) => limb([sd * 2.5, sd * 2.5, sd * 2.5], 35 + dy, 0, a, a - b, 6, 4.4);
  const arm = (sd, [a, b]) => limb([sd * 5, sd * 6.3, sd * 5.6], 24 + dy, lean * 0.6, a, a + b, 5.5, 4.6);

  const p = { yaw, headYaw: headYawOf(yaw, head), look: 0, mouth: 'open',
              sway: fr.sway - s * 2.5, hairSway: fr.hair - s * 7 };   // 進む向きと逆へなびく
  const hd = P(0, 14 + dy, lean);
  p.head = { x: Math.round(hd.x), y: Math.round(hd.y) };   // 目・口は1画素ずつ置くので整数に
  const ch = P(0, 24 + dy, lean * 0.6);
  p.chest = { x: ch.x, y: ch.y, w: Math.hypot(5.5 * c, 3 * s) };
  const wa = P(0, 30 + dy, lean * 0.2);
  p.waist = { x: wa.x, y: wa.y, w: Math.hypot(4 * c, 3 * s) };
  [p.shL, p.elL, p.hdL] = arm(-1, fr.armL);
  [p.shR, p.elR, p.hdR] = arm(1, fr.armR);
  [p.hipL, p.knL, p.ftL] = leg(-1, fr.legL);
  [p.hipR, p.knR, p.ftR] = leg(1, fr.legR);
  return p;
}
