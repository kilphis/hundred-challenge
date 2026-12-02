// 箱の中の玉。サーバ(A)でもブラウザ(B)でも同じファイルを使う。
export const W = 800;
export const H = 600;
export const DT = 1 / 60; // 固定。端末ごとに変えてはいけない(Bでズレる)

// 種つき乱数。Math.random() は端末ごとに違うので使わない。
function mulberry32(a) {
  return function () {
    a |= 0; a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export function makeWorld(n, seed = 1) {
  const rnd = mulberry32(seed);
  const w = {
    n,
    x: new Float64Array(n), y: new Float64Array(n),
    vx: new Float64Array(n), vy: new Float64Array(n),
  };
  for (let i = 0; i < n; i++) {
    w.x[i] = rnd() * W;
    w.y[i] = rnd() * H * 0.5;
    w.vx[i] = (rnd() - 0.5) * 200;
    w.vy[i] = 0;
  }
  return w;
}

// 1フレーム進める。clicks は [{x, y}, ...](このフレームで起きたクリック)。
// TODO(あなたが書く):
//   1. 重力で vy を増やす
//   2. x, y を vx, vy で動かす(時間は DT)
//   3. 壁(0〜W, 0〜H)で跳ね返す
//   4. クリックした点から玉を外へ弾く
export function step(w, clicks) {
}
