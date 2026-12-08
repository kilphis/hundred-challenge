// D3 で SVG に描く。街(1回だけ)と、道・フェロモン(毎フレーム)
import * as d3 from "d3";
import { MAP, PALETTE } from "./defs";
import type { Pt, Snap } from "./geo";
import type { Town } from "./town";

type Sel = d3.Selection<SVGGElement, unknown, null, undefined>;
export type Layers = { pher: Sel; trial: Sel; route: Sel; walker: Sel };

const line = d3.line<Pt>().x((p) => p.x).y((p) => p.y);
const blob = d3.line<Pt>().x((p) => p.x).y((p) => p.y).curve(d3.curveBasisClosed);

/** 街を描き直す。道などを載せる層を返す */
export function drawTown(svgEl: SVGSVGElement, town: Town): Layers {
  const svg = d3.select(svgEl).attr("viewBox", `0 0 ${MAP.w} ${MAP.h}`);
  svg.selectAll("*").remove();

  const defs = svg.append("defs");
  // 影: 右下へ少しずらしてぼかす(上から照らした模型の影)
  defs.append("filter").attr("id", "shadow").attr("x", "-50%").attr("y", "-50%").attr("width", "200%").attr("height", "200%")
    .append("feDropShadow").attr("dx", 3).attr("dy", 4).attr("stdDeviation", 2.2).attr("flood-color", "#1d2a12").attr("flood-opacity", 0.45);
  defs.append("filter").attr("id", "soft").append("feGaussianBlur").attr("stdDeviation", 2);

  // 畑と生け垣
  const ground = svg.append("g");
  ground.selectAll("path").data(town.fields).join("path")
    .attr("d", (f) => f.d).attr("fill", (f) => f.fill)
    .attr("stroke", PALETTE.hedge).attr("stroke-width", 5).attr("stroke-linejoin", "round");
  // 畝: 区画ごとに向きを変えた縞模様
  town.fields.forEach((f, i) => {
    if (!f.rows) return;
    defs.append("pattern").attr("id", `rows${i}`).attr("width", 7).attr("height", 7)
      .attr("patternUnits", "userSpaceOnUse").attr("patternTransform", `rotate(${f.angle})`)
      .append("rect").attr("width", 7).attr("height", 2.2).attr("fill", "#000").attr("opacity", 0.09);
    ground.append("path").attr("d", f.d).attr("fill", `url(#rows${i})`);
  });
  // 生け垣の上のハイライト(立体に見せる)
  ground.append("g").selectAll("path").data(town.fields).join("path")
    .attr("d", (f) => f.d).attr("fill", "none").attr("stroke", "#9fcf72").attr("stroke-width", 1.2)
    .attr("transform", "translate(-1,-1.5)").attr("opacity", 0.6);

  // 池: 縁の明るい帯 → 水 → 中のきらめき
  const ponds = svg.append("g");
  for (const p of town.ponds) {
    ponds.append("path").attr("d", blob(p.pts)).attr("fill", PALETTE.pondRim).attr("stroke", "#c9b98a").attr("stroke-width", 6);
    ponds.append("path").attr("d", blob(p.pts.map((q) => ({ x: p.c.x + (q.x - p.c.x) * 0.88, y: p.c.y + (q.y - p.c.y) * 0.88 }))))
      .attr("fill", PALETTE.pond);
    ponds.append("ellipse").attr("cx", p.c.x - 12).attr("cy", p.c.y - 10).attr("rx", 22).attr("ry", 6)
      .attr("fill", "#fff").attr("opacity", 0.35).attr("filter", "url(#soft)");
  }

  const pher = svg.append("g").attr("class", "pher");
  const trial = svg.append("g").attr("class", "trial");
  const route = svg.append("g").attr("class", "route");

  // 木と家は y の順に重ねる(手前のものが上)
  type Item = { y: number; draw: (g: Sel) => void };
  const items: Item[] = [];
  for (const t of town.trees)
    items.push({
      y: t.y,
      draw: (g) => {
        const s = g.append("g").attr("transform", `translate(${t.x},${t.y})`);
        s.append("circle").attr("r", t.r).attr("fill", PALETTE.treeDark).attr("filter", "url(#shadow)");
        s.append("circle").attr("r", t.r * 0.62).attr("cx", -t.r * 0.25).attr("cy", -t.r * 0.3).attr("fill", PALETTE.treeLight);
        s.append("circle").attr("r", t.r * 0.22).attr("cx", -t.r * 0.4).attr("cy", -t.r * 0.45).attr("fill", "#a6d77e").attr("opacity", 0.8);
      },
    });
  town.houses.forEach((hs, i) =>
    items.push({
      y: hs.y,
      draw: (g) => {
        const { w, h } = hs, rh = h * 0.95;
        const s = g.append("g").attr("class", "house").attr("data-i", i).attr("transform", `translate(${hs.x},${hs.y})`);
        const body = s.append("g").attr("filter", "url(#shadow)");
        body.append("rect").attr("x", -w / 2).attr("y", -h).attr("width", w).attr("height", h).attr("fill", hs.wall);
        // 屋根: 奥の面(明るい)と手前の面(暗い)
        body.append("path").attr("d", `M${-w / 2 - 3},${-h} L${-w / 2 + 1},${-h - rh} L${w / 2 - 1},${-h - rh} L${w / 2 + 3},${-h} Z`).attr("fill", hs.roof);
        body.append("path").attr("d", `M${-w / 2 - 3},${-h} L${-w / 2 - 1},${-h - rh * 0.45} L${w / 2 + 1},${-h - rh * 0.45} L${w / 2 + 3},${-h} Z`)
          .attr("fill", "#000").attr("opacity", 0.18);
        s.append("rect").attr("x", -2.5).attr("y", -7).attr("width", 5).attr("height", 7).attr("fill", "#6b4a2e");
        for (const wx of [-w / 2 + 3, w / 2 - 7])
          s.append("rect").attr("class", "win").attr("x", wx).attr("y", -h + 3).attr("width", 4).attr("height", 4).attr("fill", "#7fa7c4");
      },
    }),
  );
  const props = svg.append("g");
  items.sort((a, b) => a.y - b.y).forEach((it) => it.draw(props));

  const walker = svg.append("g").attr("class", "walker");
  return { pher, trial, route, walker };
}

/** 毎フレーム: フェロモン・考え中の道・最良の道 */
export function drawSnap(L: Layers, town: Town, s: Snap | null) {
  const P = town.houses, n = P.length;

  // フェロモン(蟻コロニーのときだけ)。濃い辺だけ線にする
  type E = { k: number; a: Pt; b: Pt; r: number };
  const edges: E[] = [];
  if (s?.pher && s.pherMax) {
    for (let i = 0; i < n; i++)
      for (let j = i + 1; j < n; j++) {
        const r = s.pher[i * n + j] / s.pherMax;
        if (r > 0.04) edges.push({ k: i * n + j, a: P[i], b: P[j], r });
      }
  }
  L.pher.selectAll<SVGLineElement, E>("line").data(edges, (e) => e.k).join("line")
    .attr("x1", (e) => e.a.x).attr("y1", (e) => e.a.y).attr("x2", (e) => e.b.x).attr("y2", (e) => e.b.y)
    .attr("stroke", PALETTE.pher).attr("stroke-linecap", "round")
    .attr("stroke-width", (e) => 1 + e.r * 7).attr("opacity", (e) => 0.15 + e.r * 0.7);

  // 考え中の道(白い点線)。最良と同じ形なら出さない
  const showTrial = s && s.tour.length > 1 && (!s.closed || s.tour !== s.best);
  const tpts = showTrial ? s!.tour.map((i) => P[i]) : [];
  if (showTrial && s!.closed) tpts.push(tpts[0]);
  L.trial.selectAll("path").data(showTrial ? [tpts] : []).join("path")
    .attr("d", (d) => line(d)).attr("fill", "none").attr("stroke", PALETTE.trial)
    .attr("stroke-width", 2).attr("stroke-dasharray", "2 5").attr("stroke-linecap", "round").attr("opacity", 0.9);

  // 最良の道: 砂利の小道(縁 → 道 → 足あとの点線)
  const bpts = s && s.best.length ? s.best.map((i) => P[i]) : [];
  if (bpts.length) bpts.push(bpts[0]);
  const layers = [
    { stroke: PALETTE.path, w: 9, dash: null, op: 0.35 },
    { stroke: PALETTE.pathEdge, w: 5.5, dash: null, op: 0.95 },
    { stroke: PALETTE.path, w: 1.6, dash: "1 6", op: 0.9 },
  ];
  L.route.selectAll<SVGPathElement, (typeof layers)[0]>("path").data(bpts.length ? layers : []).join("path")
    .attr("d", line(bpts)).attr("fill", "none").attr("stroke", (l) => l.stroke).attr("stroke-width", (l) => l.w)
    .attr("stroke-dasharray", (l) => l.dash).attr("stroke-linecap", "round").attr("stroke-linejoin", "round").attr("opacity", (l) => l.op);
}
