// 表の座標(純関数。DOM を触らない)。葉(1回戦の席)を等間隔に置き、上の試合は下の2つの中点。
// orient: "ltr"(左→右) | "btt"(下→上 = 勝ちのぼる)。N=2〜16 で同じ式。
import { D } from "./defs.js";

export const sizeFor = (n) => { let b = 2; while (b < n) b *= 2; return b; };

/** サイズだけから作る型枠(抽選の演出・ロビーの下絵用)。id と next はサーバーと同じ決まり */
export function skeleton(size) {
  const rounds = Math.round(Math.log2(size));
  const matches = [];
  for (let r = 0; r < rounds; r++) {
    for (let i = 0; i < size >> (r + 1); i++) {
      matches.push({
        id: `r${r}m${i}`, round: r, index: i,
        a: { pid: null, from: r ? `winner:r${r - 1}m${2 * i}` : "seed" },
        b: { pid: null, from: r ? `winner:r${r - 1}m${2 * i + 1}` : "seed" },
        next: r + 1 < rounds ? { match: `r${r + 1}m${i >> 1}`, side: i % 2 ? "b" : "a" } : null,
        state: "waiting", winner: null, reason: null,
      });
    }
  }
  return { size, rounds, matches };
}

export function layout(bracket, orient = "ltr", opts = D.layout) {
  const size = bracket.size ?? 2 ** bracket.rounds;
  const rounds = bracket.rounds ?? Math.round(Math.log2(size));
  const horiz = orient === "ltr";
  const pitch = opts.pitch[horiz ? "ltr" : "btt"];
  const gap = opts.gap[horiz ? "ltr" : "btt"];
  const pad = opts.pad;
  const crossLen = size * pitch;
  const axisLen = (rounds + 2) * gap; // 列 0(葉)〜rounds(決勝)+1(優勝)
  const width = 2 * pad + (horiz ? axisLen : crossLen);
  const height = 2 * pad + (horiz ? crossLen : axisLen);
  // col, cross(葉の単位 = pitch 倍)→ 画面座標
  const at = (col, cross) => {
    const a = (col + 0.5) * gap, c = cross * pitch;
    return horiz ? { x: pad + a, y: pad + c } : { x: pad + c, y: pad + axisLen - a };
  };
  const byId = new Map((bracket.matches ?? []).map((m) => [m.id, m]));

  const leaves = [];
  for (let k = 0; k < size; k++) {
    const mid = `r0m${k >> 1}`, side = k % 2 ? "b" : "a";
    const m = byId.get(mid);
    leaves.push({ k, matchId: mid, side, cross: k + 0.5, ...at(0, k + 0.5), bye: !!m && m[side]?.from === "bye" });
  }

  const nodes = [], nodeById = {}, lines = [];
  const line = (from, to, matchId, side) => {
    const d = horiz
      ? `M${from.x} ${from.y}H${(from.x + to.x) / 2}V${to.y}H${to.x}`
      : `M${from.x} ${from.y}V${(from.y + to.y) / 2}H${to.x}V${to.y}`;
    lines.push({ id: `${matchId}:${side}`, matchId, side, from, to, d });
  };
  for (let r = 0; r < rounds; r++) {
    for (let i = 0; i < size >> (r + 1); i++) {
      const id = `r${r}m${i}`;
      const kids = r === 0
        ? [{ type: "leaf", k: 2 * i, ...leaves[2 * i] }, { type: "leaf", k: 2 * i + 1, ...leaves[2 * i + 1] }]
        : [`r${r - 1}m${2 * i}`, `r${r - 1}m${2 * i + 1}`].map((c) => ({ type: "node", id: c, ...nodeById[c] }));
      const cross = (kids[0].cross + kids[1].cross) / 2;
      const m = byId.get(id);
      const n = { id, round: r, index: i, cross, ...at(r + 1, cross), kids: kids.map((c) => (c.type === "leaf" ? { type: "leaf", k: c.k } : { type: "node", id: c.id })), bye: !!m && (m.reason === "bye" || m.a?.from === "bye" || m.b?.from === "bye") };
      nodes.push(n); nodeById[id] = n;
      line(kids[0], n, id, "a");
      line(kids[1], n, id, "b");
    }
  }
  const final = nodeById[`r${rounds - 1}m0`];
  const champion = { cross: final.cross, ...at(rounds + 1, final.cross) };
  const champLine = { from: { x: final.x, y: final.y }, to: { x: champion.x, y: champion.y } };
  champLine.d = `M${final.x} ${final.y}L${champion.x} ${champion.y}`;
  return { orient, size, rounds, pitch, gap, pad, width, height, leaves, nodes, nodeById, lines, champion, champLine };
}

/** 自分の次の試合(まだ終わっていない最小ラウンドの試合)を探す。なければ null */
export function nextMatchOf(bracket, pid) {
  if (!bracket || !pid) return null;
  let best = null;
  for (const m of bracket.matches) {
    if (m.state === "done") continue;
    const mine = m.a?.pid === pid || m.b?.pid === pid;
    // まだ相手待ちでも、自分が下の試合の勝者側に居れば「次の試合」候補にする
    if (mine && (!best || m.round < best.round)) best = m;
  }
  return best;
}
