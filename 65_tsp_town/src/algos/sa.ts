// 焼きなまし法: 道の一部を逆向きにする手を乱数で選び、悪くなる手も温度に応じて受け入れる
import { ALGO } from "../defs";
import { type Algo, type Snap, randomTour, reverse, tourLen, twoOptDelta } from "../geo";

export function* sa(D: Float64Array, n: number): Algo {
  const P = ALGO.sa;
  let avg = 0;
  for (let i = 0; i < n * n; i++) avg += D[i];
  avg /= n * (n - 1);

  const t0 = avg * P.t0Ratio, tMin = avg * P.tMinRatio;
  const total = n * P.movesPerCity;
  const alpha = Math.pow(tMin / t0, 1 / total); // total 手で t0 → tMin
  let T = t0;

  const tour = randomTour(n);
  let len = tourLen(tour, D, n);
  const snap: Snap = { tour, closed: true, best: tour.slice(), bestLen: len, phase: "高温", info: [] };
  let moves = 0, accepted = 0, worse = 0;

  while (T > tMin) {
    const a = Math.floor(Math.random() * (n - 1));
    const b = Math.floor(Math.random() * (n - 1));
    const i = Math.min(a, b), j = Math.max(a, b) + 1;
    if (j - i < 2 || (i === 0 && j === n - 1)) continue;

    const d = twoOptDelta(tour, i, j, D, n);
    // 良くなるなら必ず、悪くなるなら確率 exp(-d/T) で受け入れる
    if (d < 0 || Math.random() < Math.exp(-d / T)) {
      reverse(tour, i + 1, j);
      len += d;
      accepted++;
      if (d > 0) worse++;
      if (len < snap.bestLen - 1e-9) { snap.bestLen = len; snap.best = tour.slice(); }
    }
    moves++;
    T *= alpha;
    const r = T / t0;
    snap.phase = r > 0.2 ? "高温" : r > 0.01 ? "冷却中" : "低温";
    if (moves % 50 === 0 || moves < 50)
      snap.info = [
        ["温度", T.toFixed(2)],
        ["試した手", moves.toLocaleString()],
        ["受け入れた悪化", worse.toLocaleString()],
        ["いまの長さ", Math.round(len).toLocaleString()],
      ];
    yield snap;
  }
  snap.phase = "完了";
  snap.bestLen = tourLen(snap.best, D, n);
  void accepted;
  return snap;
}
