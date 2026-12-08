// 都市・距離・巡回路の長さ。アルゴリズム全部が使う土台

export type Pt = { x: number; y: number };

/** アルゴリズムが1手ごとに返す途中経過。配列は使い回すので、描く側は読むだけにする */
export type Snap = {
  tour: number[]; // いま考えている道(構築中は途中までの開いた道)
  closed: boolean; // tour が一周しているか
  best: number[]; // これまでの最良の巡回路(一周)。まだ無ければ []
  bestLen: number;
  phase: string; // 「構築」「2-opt」など
  info: [string, string][]; // パネルに出す (名前, 値)
  pher?: Float64Array; // 蟻コロニーのフェロモン(n×n)
  pherMax?: number;
};

export type Algo = Generator<Snap, Snap, void>;

/** 種つき乱数(街の形を種で再現するため) */
export function mulberry32(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

/** 距離行列。D[i*n+j] */
export function distMatrix(pts: Pt[]): Float64Array {
  const n = pts.length;
  const D = new Float64Array(n * n);
  for (let i = 0; i < n; i++)
    for (let j = i + 1; j < n; j++) {
      const d = Math.hypot(pts[i].x - pts[j].x, pts[i].y - pts[j].y);
      D[i * n + j] = D[j * n + i] = d;
    }
  return D;
}

/** 一周の長さ */
export function tourLen(t: number[], D: Float64Array, n: number): number {
  let s = 0;
  for (let i = 0; i < t.length; i++) s += D[t[i] * n + t[(i + 1) % t.length]];
  return s;
}

/** 0..n-1 をシャッフルした巡回路 */
export function randomTour(n: number, rnd = Math.random): number[] {
  const t = Array.from({ length: n }, (_, i) => i);
  for (let i = n - 1; i > 0; i--) {
    const j = Math.floor(rnd() * (i + 1));
    [t[i], t[j]] = [t[j], t[i]];
  }
  return t;
}

/** t[i..j] を逆順にする(2-opt の一手) */
export function reverse(t: number[], i: number, j: number): void {
  while (i < j) {
    const x = t[i];
    t[i] = t[j];
    t[j] = x;
    i++;
    j--;
  }
}

/** 道 a-b と c-d を a-c と b-d に繋ぎ替えたときの長さの変化(2-opt) */
export function twoOptDelta(t: number[], i: number, j: number, D: Float64Array, n: number): number {
  const a = t[i], b = t[i + 1], c = t[j], d = t[(j + 1) % t.length];
  return D[a * n + c] + D[b * n + d] - D[a * n + b] - D[c * n + d];
}

export const fmt = (x: number) => (isFinite(x) ? Math.round(x).toLocaleString() : "—");
