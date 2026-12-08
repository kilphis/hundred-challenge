// セールスマン: いまの最良の巡回路を歩き続ける。道が変わったら、向かっていた家から新しい道を続ける
import type * as d3 from "d3";
import { PALETTE, WALK } from "./defs";
import type { Pt } from "./geo";

export class Walker {
  pos: Pt;
  private tour: number[] = [];
  private idx = 0; // tour[idx] へ向かっている
  private wait = 0;
  private face = 1;
  private t = 0;
  private body: d3.Selection<SVGGElement, unknown, null, undefined>;
  private legs: d3.Selection<SVGLineElement, number, SVGGElement, unknown>;
  visits = 0;

  constructor(private g: d3.Selection<SVGGElement, unknown, null, undefined>, private houses: Pt[]) {
    this.pos = { ...houses[0] };
    g.selectAll("*").remove();
    g.append("ellipse").attr("rx", 7).attr("ry", 2.6).attr("fill", "#1d2a12").attr("opacity", 0.35);
    this.body = g.append("g");
    const b = this.body;
    this.legs = b.selectAll<SVGLineElement, number>("line").data([-2, 2]).join("line")
      .attr("stroke", PALETTE.hat).attr("stroke-width", 2.2).attr("stroke-linecap", "round");
    b.append("rect").attr("x", -4.5).attr("y", -15).attr("width", 9).attr("height", 10).attr("rx", 3).attr("fill", PALETTE.suit);
    b.append("path").attr("d", "M-1,-15 L0,-10 L1,-15 Z").attr("fill", "#d04a3a"); // ネクタイ
    b.append("circle").attr("cy", -19).attr("r", 4.2).attr("fill", PALETTE.skin);
    b.append("rect").attr("x", -5.5).attr("y", -22.6).attr("width", 11).attr("height", 1.6).attr("rx", 0.8).attr("fill", PALETTE.hat);
    b.append("rect").attr("x", -3.6).attr("y", -26).attr("width", 7.2).attr("height", 4).attr("rx", 1).attr("fill", PALETTE.hat);
    b.append("rect").attr("x", 4).attr("y", -9).attr("width", 6).attr("height", 4.5).attr("rx", 1).attr("fill", PALETTE.bag); // かばん
    this.draw(0);
  }

  /** 新しい最良の道を受け取る */
  setTour(tour: number[]) {
    if (tour === this.tour || !tour.length) return;
    const target = this.tour.length ? this.tour[this.idx] : tour[0];
    this.tour = tour;
    this.idx = Math.max(0, tour.indexOf(target));
  }

  update(dtMs: number) {
    this.t += dtMs / 1000;
    if (!this.tour.length) return this.draw(0);
    if (this.wait > 0) { this.wait -= dtMs; return this.draw(0); }
    const goal = this.houses[this.tour[this.idx]];
    const dx = goal.x - this.pos.x, dy = goal.y - this.pos.y, d = Math.hypot(dx, dy);
    const step = (WALK.speed * dtMs) / 1000;
    if (d <= step) {
      this.pos = { ...goal };
      this.idx = (this.idx + 1) % this.tour.length;
      this.wait = WALK.stayMs;
      this.visits++;
      return this.draw(0);
    }
    this.pos.x += (dx / d) * step;
    this.pos.y += (dy / d) * step;
    if (Math.abs(dx) > 0.5) this.face = dx > 0 ? 1 : -1;
    this.draw(1);
  }

  private draw(moving: number) {
    const ph = this.t * WALK.bobHz * Math.PI * 2;
    const bob = moving ? -Math.abs(Math.sin(ph)) * WALK.bobPx : 0;
    this.g.attr("transform", `translate(${this.pos.x},${this.pos.y}) scale(${WALK.scale})`);
    this.body.attr("transform", `translate(0,${bob}) scale(${this.face},1)`);
    this.legs.attr("x1", (x) => x).attr("y1", -6)
      .attr("x2", (x, i) => x + (moving ? Math.sin(ph + i * Math.PI) * 2.5 : 0)).attr("y2", 0);
  }
}
