// 蟻コロニー最適化: 蟻がフェロモンと近さで次の家を選び、短い巡回ほど濃くフェロモンを残す
import { ALGO } from "../defs";
import { type Algo, type Snap, tourLen } from "../geo";

export function* aco(D: Float64Array, n: number): Algo {
  const P = ALGO.aco;
  const ants = Math.max(10, n);
  // 初期フェロモン: 最近傍くらいの長さを目安に 1/(n×L)
  let roughLen = 0;
  for (let i = 0; i < n; i++) {
    let m = Infinity;
    for (let j = 0; j < n; j++) if (j !== i) m = Math.min(m, D[i * n + j]);
    roughLen += m * 1.3;
  }
  const tau0 = 1 / (n * roughLen);
  const pher = new Float64Array(n * n).fill(tau0);
  const eta = new Float64Array(n * n); // 近さ = (1/距離)^beta を先に計算
  for (let i = 0; i < n * n; i++) eta[i] = D[i] > 0 ? Math.pow(1 / D[i], P.beta) : 0;

  const snap: Snap = { tour: [], closed: true, best: [], bestLen: Infinity, phase: "探索", info: [], pher, pherMax: tau0 };
  const w = new Float64Array(n);
  const visited = new Uint8Array(n);

  for (let it = 0; it < P.iters; it++) {
    const tours: number[][] = [];
    const lens: number[] = [];
    for (let a = 0; a < ants; a++) {
      visited.fill(0);
      const t = [Math.floor(Math.random() * n)];
      visited[t[0]] = 1;
      for (let k = 1; k < n; k++) {
        const cur = t[k - 1];
        let sum = 0;
        for (let j = 0; j < n; j++) {
          w[j] = visited[j] ? 0 : Math.pow(pher[cur * n + j], P.alpha) * eta[cur * n + j];
          sum += w[j];
        }
        // 重みに比例した確率で次の家を選ぶ(ルーレット)
        let r = Math.random() * sum, nx = -1;
        for (let j = 0; j < n; j++) {
          if (!w[j]) continue;
          nx = j;
          r -= w[j];
          if (r <= 0) break;
        }
        t.push(nx);
        visited[nx] = 1;
      }
      const L = tourLen(t, D, n);
      tours.push(t);
      lens.push(L);
      if (L < snap.bestLen - 1e-9) { snap.bestLen = L; snap.best = t.slice(); }
    }

    // 蒸発してから、各蟻が自分の道に Q/L を足す。最良の道には elite 倍を追加
    for (let i = 0; i < n * n; i++) pher[i] *= 1 - P.rho;
    const deposit = (t: number[], amt: number) => {
      for (let k = 0; k < n; k++) {
        const a = t[k], b = t[(k + 1) % n];
        pher[a * n + b] += amt;
        pher[b * n + a] += amt;
      }
    };
    tours.forEach((t, i) => deposit(t, P.q / lens[i]));
    deposit(snap.best, (P.elite * P.q) / snap.bestLen);

    let mx = 0;
    for (let i = 0; i < n * n; i++) if (pher[i] > mx) mx = pher[i];
    snap.pherMax = mx;
    const bi = lens.indexOf(Math.min(...lens));
    snap.tour = tours[bi];
    snap.phase = it < P.iters * 0.3 ? "探索" : "収束";
    snap.info = [
      ["反復", `${it + 1} / ${P.iters}`],
      ["蟻の数", `${ants}`],
      ["この回の最良", Math.round(lens[bi]).toLocaleString()],
    ];
    yield snap;
  }
  snap.phase = "完了";
  snap.tour = snap.best;
  return snap;
}
