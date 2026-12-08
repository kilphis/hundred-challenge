// 最近傍法で道を作り、2-opt で交差をほどく
import { type Algo, type Snap, reverse, tourLen, twoOptDelta } from "../geo";

export function* nn2opt(D: Float64Array, n: number): Algo {
  const snap: Snap = { tour: [0], closed: false, best: [], bestLen: Infinity, phase: "構築", info: [] };
  const used = new Uint8Array(n);
  used[0] = 1;

  // 1. 最近傍: いまの家から、まだ行っていない一番近い家へ
  for (let k = 1; k < n; k++) {
    const cur = snap.tour[snap.tour.length - 1];
    let nx = -1, nd = Infinity;
    for (let j = 0; j < n; j++) if (!used[j] && D[cur * n + j] < nd) { nd = D[cur * n + j]; nx = j; }
    used[nx] = 1;
    snap.tour.push(nx);
    snap.info = [["訪れた家", `${k + 1} / ${n}`]];
    yield snap;
  }
  snap.closed = true;
  snap.best = snap.tour.slice();
  snap.bestLen = tourLen(snap.tour, D, n);
  const nnLen = snap.bestLen;

  // 2. 2-opt: 道を2本選び、繋ぎ替えて短くなるなら間を逆向きにする。改善が無くなるまで
  snap.phase = "2-opt";
  let swaps = 0, improved = true, checks = 0;
  while (improved) {
    improved = false;
    for (let i = 0; i < n - 1; i++) {
      for (let j = i + 2; j < n; j++) {
        if (i === 0 && j === n - 1) continue; // 同じ2本になる
        checks++;
        const d = twoOptDelta(snap.tour, i, j, D, n);
        if (d < -1e-9) {
          reverse(snap.tour, i + 1, j);
          swaps++;
          improved = true;
          snap.best = snap.tour.slice();
          snap.bestLen += d;
          snap.info = [["最近傍の長さ", Math.round(nnLen).toLocaleString()], ["ほどいた交差", `${swaps}`]];
          yield snap;
        } else if (checks % n === 0) {
          yield snap; // 改善が無くても時々返して、画面が止まらないように
        }
      }
    }
  }
  snap.phase = "完了";
  snap.bestLen = tourLen(snap.best, D, n);
  return snap;
}
