// 遺伝的アルゴリズム: 巡回路を個体にして、順序交叉(OX)と突然変異(一部を逆向き)で世代を重ねる
import { ALGO } from "../defs";
import { type Algo, type Snap, randomTour, reverse, tourLen } from "../geo";

/** 順序交叉: 親1から一区間をそのまま写し、残りは親2に出てくる順に埋める */
function ox(p1: number[], p2: number[], n: number): number[] {
  const a = Math.floor(Math.random() * n), b = Math.floor(Math.random() * n);
  const lo = Math.min(a, b), hi = Math.max(a, b);
  const child = new Array<number>(n).fill(-1);
  const has = new Uint8Array(n);
  for (let i = lo; i <= hi; i++) { child[i] = p1[i]; has[p1[i]] = 1; }
  let k = (hi + 1) % n;
  for (let s = 0; s < n; s++) {
    const c = p2[(hi + 1 + s) % n];
    if (has[c]) continue;
    child[k] = c;
    k = (k + 1) % n;
  }
  return child;
}

export function* ga(D: Float64Array, n: number): Algo {
  const P = ALGO.ga;
  let pop = Array.from({ length: P.pop }, () => randomTour(n));
  let fit = pop.map((t) => tourLen(t, D, n));
  const snap: Snap = { tour: [], closed: true, best: [], bestLen: Infinity, phase: "世代交代", info: [] };
  let gen = 0, stall = 0;

  // トーナメント選択: 何人か選んで一番短い道を親にする
  const pick = () => {
    let bi = Math.floor(Math.random() * pop.length);
    for (let k = 1; k < P.tour; k++) {
      const j = Math.floor(Math.random() * pop.length);
      if (fit[j] < fit[bi]) bi = j;
    }
    return pop[bi];
  };

  while (gen < P.maxGen && stall < P.stall) {
    const order = fit.map((f, i) => [f, i]).sort((a, b) => a[0] - b[0]);
    const genBest = order[0][1];
    if (fit[genBest] < snap.bestLen - 1e-9) {
      snap.bestLen = fit[genBest];
      snap.best = pop[genBest].slice();
      stall = 0;
    } else stall++;
    snap.tour = pop[genBest];
    const avg = fit.reduce((a, b) => a + b, 0) / fit.length;
    snap.info = [
      ["世代", `${gen}`],
      ["この世代の最良", Math.round(fit[genBest]).toLocaleString()],
      ["平均", Math.round(avg).toLocaleString()],
      ["改善なし", `${stall} 世代`],
    ];
    yield snap;

    // 次の世代: 上位はそのまま残し(エリート)、残りは交叉+突然変異
    const next: number[][] = order.slice(0, P.elite).map(([, i]) => pop[i].slice());
    while (next.length < P.pop) {
      const c = ox(pick(), pick(), n);
      if (Math.random() < P.mutate) {
        const a = Math.floor(Math.random() * n), b = Math.floor(Math.random() * n);
        reverse(c, Math.min(a, b), Math.max(a, b));
      }
      next.push(c);
    }
    pop = next;
    fit = pop.map((t) => tourLen(t, D, n));
    gen++;
  }
  snap.phase = "完了";
  snap.tour = snap.best;
  return snap;
}
