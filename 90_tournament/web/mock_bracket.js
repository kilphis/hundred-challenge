// サーバー(src/bracket.gleam)と同じ決まりの組み合わせ。mock_net.js とテストが使う。通信は知らない。
import { sizeFor, skeleton } from "./layout.js";

export function order(b) {
  if (b <= 1) return [0];
  return order(b / 2).flatMap((s) => [s, b - 1 - s]);
}

function rngOf(seed) {
  let s = (seed >>> 0) || 1;
  return () => { s ^= s << 13; s >>>= 0; s ^= s >>> 17; s ^= s << 5; s >>>= 0; return s / 4294967296; };
}

export function shuffle(arr, seed) {
  const r = rngOf(seed), a = arr.slice();
  for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(r() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; }
  return a;
}

/** pids → ブラケット。不戦勝は作ったその場で処理済み */
export function makeBracket(pids, seed = 1) {
  const n = pids.length, size = sizeFor(n);
  const br = skeleton(size);
  br.order = order(size);
  br.seeds = shuffle(pids, seed); // seed 番号 → pid
  const side = (s) => (s < n ? { pid: br.seeds[s], from: "seed" } : { pid: null, from: "bye" });
  const byId = Object.fromEntries(br.matches.map((m) => [m.id, m]));
  for (let i = 0; i < size / 2; i++) {
    const m = byId[`r0m${i}`];
    m.a = side(br.order[2 * i]); m.b = side(br.order[2 * i + 1]);
    m.state = m.a.pid && m.b.pid ? "ready" : "waiting";
  }
  for (const m of br.matches) {
    if (m.a.from === "bye") finish(br, m.id, "b", "bye");
    else if (m.b.from === "bye") finish(br, m.id, "a", "bye");
  }
  return br;
}

/** 試合 id を side("a"|"b") の勝ちで終え、勝者を次へ入れる。次の試合が両側そろえば ready */
export function finish(br, id, winnerSide, reason = "played") {
  const m = br.matches.find((x) => x.id === id);
  m.state = "done"; m.winner = winnerSide; m.reason = reason;
  const pid = m[winnerSide].pid;
  if (m.next) {
    const nx = br.matches.find((x) => x.id === m.next.match);
    nx[m.next.side] = { ...nx[m.next.side], pid };
    if (nx.a.pid && nx.b.pid) nx.state = "ready";
  }
  return pid;
}
