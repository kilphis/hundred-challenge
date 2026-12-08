// 確かめ: 小さな街では総当たりの最短と比べ、大きな街では各アルゴリズムの長さと時間を並べる
//   npm run check
import { ALGOS } from "../src/algos";
import { ALGO_NAMES, type AlgoId } from "../src/defs";
import { distMatrix, mulberry32, tourLen, type Pt } from "../src/geo";

function brute(D: Float64Array, n: number): number {
  let best = Infinity;
  const rest = Array.from({ length: n - 1 }, (_, i) => i + 1);
  const perm = (k: number) => {
    if (k === rest.length) { best = Math.min(best, tourLen([0, ...rest], D, n)); return; }
    for (let i = k; i < rest.length; i++) {
      [rest[k], rest[i]] = [rest[i], rest[k]]; perm(k + 1); [rest[k], rest[i]] = [rest[i], rest[k]];
    }
  };
  perm(0);
  return best;
}

function run(id: AlgoId, D: Float64Array, n: number) {
  const g = ALGOS[id](D, n);
  const t0 = performance.now();
  let r = g.next();
  while (!r.done) r = g.next();
  const s = r.value;
  // 巡回路が全員1回ずつか
  const ok = s.best.length === n && new Set(s.best).size === n;
  const lenOk = Math.abs(tourLen(s.best, D, n) - s.bestLen) < 1e-6;
  return { len: s.bestLen, ms: performance.now() - t0, ok: ok && lenOk };
}

for (const n of [9, 40, 100]) {
  const rnd = mulberry32(n);
  const pts: Pt[] = Array.from({ length: n }, () => ({ x: rnd() * 1000, y: rnd() * 700 }));
  const D = distMatrix(pts);
  const opt = n <= 10 ? brute(D, n) : NaN;
  console.log(`\n都市 ${n}` + (n <= 10 ? `  総当たりの最短 ${opt.toFixed(1)}` : ""));
  for (const id of Object.keys(ALGOS) as AlgoId[]) {
    const r = run(id, D, n);
    const gap = n <= 10 ? `  差 ${(((r.len - opt) / opt) * 100).toFixed(2)}%` : "";
    console.log(`  ${ALGO_NAMES[id].padEnd(10, "　")} ${r.len.toFixed(1).padStart(8)}  ${r.ms.toFixed(0).padStart(6)}ms  ${r.ok ? "OK" : "壊れている"}${gap}`);
  }
}
