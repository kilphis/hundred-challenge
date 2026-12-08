// 最良の長さが縮んでいく様子(パネルの小さな折れ線)
import * as d3 from "d3";

const W = 300, H = 110, M = { l: 44, r: 8, t: 8, b: 18 };

export class Chart {
  private hist: [number, number][] = [];
  private svg: d3.Selection<SVGSVGElement, unknown, null, undefined>;

  constructor(el: SVGSVGElement) {
    this.svg = d3.select(el).attr("viewBox", `0 0 ${W} ${H}`);
  }

  reset() { this.hist = []; this.draw(); }

  /** step 手目で最良が len だった */
  push(step: number, len: number) {
    if (!isFinite(len)) return;
    const last = this.hist[this.hist.length - 1];
    if (last && last[1] === len) { last[0] = step; return; } // 変わらない間は右へ伸ばすだけ
    if (last) this.hist.push([step, last[1]]); // 階段にする
    this.hist.push([step, len]);
  }

  draw() {
    const h = this.hist;
    const x = d3.scaleLinear().domain([0, Math.max(1, d3.max(h, (d) => d[0]) ?? 1)]).range([M.l, W - M.r]);
    const ext = d3.extent(h, (d) => d[1]) as [number, number];
    const y = d3.scaleLinear().domain(h.length ? [ext[0] * 0.98, ext[1] * 1.01] : [0, 1]).nice().range([H - M.b, M.t]);

    this.svg.selectAll<SVGGElement, null>("g.y").data([null]).join("g").attr("class", "y")
      .attr("transform", `translate(${M.l},0)`)
      .call(d3.axisLeft(y).ticks(3).tickSize(-(W - M.l - M.r)).tickFormat(d3.format(",d")))
      .call((g) => g.select(".domain").remove());
    this.svg.selectAll<SVGGElement, null>("g.x").data([null]).join("g").attr("class", "x")
      .attr("transform", `translate(0,${H - M.b})`)
      .call(d3.axisBottom(x).ticks(4).tickFormat((d) => (Number.isInteger(+d) ? d3.format("~s")(+d) : "")))
      .call((g) => g.select(".domain").remove());

    const area = d3.area<[number, number]>().x((d) => x(d[0])).y0(H - M.b).y1((d) => y(d[1]));
    const line = d3.line<[number, number]>().x((d) => x(d[0])).y((d) => y(d[1]));
    this.svg.selectAll("path.area").data([h]).join("path").attr("class", "area").attr("d", area);
    this.svg.selectAll("path.line").data([h]).join("path").attr("class", "line").attr("d", line);
  }
}
