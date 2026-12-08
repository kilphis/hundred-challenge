// 街を作る: 家(=都市)・畑の区画(ボロノイ)・池・木。種が同じなら同じ街
import { Delaunay } from "d3";
import { MAP, PALETTE, TOWN } from "./defs";
import { mulberry32, type Pt } from "./geo";

export type House = Pt & { wall: string; roof: string; w: number; h: number };
export type Field = { d: string; fill: string; rows: boolean; angle: number };
export type Pond = { pts: Pt[]; c: Pt; r: number };
export type Tree = Pt & { r: number };
export type Town = { seed: number; houses: House[]; fields: Field[]; ponds: Pond[]; trees: Tree[] };

export function makeTown(seed: number, count: number): Town {
  const rnd = mulberry32(seed);
  const { w, h, margin } = MAP;
  const pick = <T>(a: T[]) => a[Math.floor(rnd() * a.length)];

  // 池: いびつな丸。家は池の上に置かない
  const ponds: Pond[] = [];
  for (let k = 0; k < TOWN.ponds; k++) {
    const c = { x: margin + rnd() * (w - 2 * margin), y: margin + rnd() * (h - 2 * margin) };
    const r = 45 + rnd() * 40;
    const pts = Array.from({ length: 10 }, (_, i) => {
      const a = (i / 10) * Math.PI * 2;
      const rr = r * (0.75 + rnd() * 0.45);
      return { x: c.x + Math.cos(a) * rr * 1.3, y: c.y + Math.sin(a) * rr };
    });
    ponds.push({ pts, c, r: r * 1.35 });
  }
  const inPond = (p: Pt, pad: number) => ponds.some((q) => Math.hypot(p.x - q.c.x, p.y - q.c.y) < q.r + pad);

  // 家: 互いに minGap 以上離して置く。詰まったら間隔を少し縮める
  const houses: House[] = [];
  let gap = TOWN.minGap, tries = 0;
  while (houses.length < count) {
    const p = { x: margin + rnd() * (w - 2 * margin), y: margin + rnd() * (h - 2 * margin) };
    if (++tries > 4000) { gap *= 0.85; tries = 0; }
    if (inPond(p, 18) || houses.some((q) => Math.hypot(p.x - q.x, p.y - q.y) < gap)) continue;
    houses.push({ ...p, wall: pick(PALETTE.wall), roof: pick(PALETTE.roof), w: 20 + rnd() * 8, h: 13 + rnd() * 5 });
  }

  // 畑: 種の点からボロノイ図を作り、区画ごとに色と畝(うね)の向き
  const seeds = Array.from({ length: TOWN.fields }, () => [rnd() * w, rnd() * h] as [number, number]);
  const vor = Delaunay.from(seeds).voronoi([-20, -20, w + 20, h + 20]);
  const fields: Field[] = seeds.map((_, i) => ({
    d: vor.renderCell(i),
    fill: pick(PALETTE.fields),
    rows: rnd() < 0.45,
    angle: Math.floor(rnd() * 180),
  }));

  // 木: 家と池を避けて、区画の境(生け垣)の近くに寄せる
  const trees: Tree[] = [];
  tries = 0;
  while (trees.length < TOWN.trees && tries++ < 20000) {
    const p = { x: rnd() * w, y: rnd() * h };
    if (inPond(p, 6) || houses.some((q) => Math.hypot(p.x - q.x, p.y - q.y) < 30)) continue;
    // 一番近い種と二番目に近い種の距離が近い = 境界の近く
    let d1 = Infinity, d2 = Infinity;
    for (const [sx, sy] of seeds) {
      const d = Math.hypot(p.x - sx, p.y - sy);
      if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) d2 = d;
    }
    if (d2 - d1 > 14 && rnd() < 0.9) continue;
    trees.push({ ...p, r: 6 + rnd() * 6 });
  }
  trees.sort((a, b) => a.y - b.y);

  return { seed, houses, fields, ponds, trees };
}
