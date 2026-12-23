// ホスト用の診断: サーバーが見た事実(p.link)から、いま誰がどんな状態か・接続待ちの原因は何かを言い当てる。
// 文言は defs.js の D.diag。判定は「事実 → 原因」の対応だけで、サーバーには持たない。
import { D } from "./defs.js";

const sec = (ms) => Math.max(0, Math.round(ms / 1000));

/** p: people の1人(host にだけ link が付く)。now: サーバー時刻(ms)。
 *  返り値 { kind: "watching"|"hidden"|"away"|"unknown", label, cause, notes[] } */
export function diagnose(p, now) {
  const T = D.diag, l = p.link;
  if (p.bot) return { kind: "watching", label: "BOT", cause: null, notes: [] };
  if (!l) return { kind: p.away ? "away" : "unknown", label: p.away ? T.state.away : T.state.unknown, cause: null, notes: [] };
  const notes = [];
  if (l.binds > 1) notes.push(T.rebinds(l.binds - 1));
  if (l.drop) {
    const r = T.drop[l.drop.code] ?? T.drop.other(l.drop.code);
    notes.push(T.lastDrop(T.ago(sec(now - l.drop.at)), r, l.drop.ms, l.drop.hidden, l.drop.online));
  }
  if (!p.away) {
    const hidden = l.vis === "hidden";
    return { kind: hidden ? "hidden" : "watching", label: hidden ? T.state.hidden : T.state.watching, cause: hidden ? T.hiddenNow(sec(now - l.visAt)) : null, notes };
  }
  const closed = l.conns === 0;
  let cause;
  if (closed) cause = l.vis === "hidden" ? T.cause.closedHidden : !l.online ? T.cause.closedOffline : l.vis === "" ? T.cause.closedSilent : T.cause.closedVisible;
  else cause = l.vis === "hidden" ? T.cause.openHidden : T.cause.openStuck;
  const since = closed && l.detachAt ? l.detachAt : l.seenAt;
  notes.unshift(`${T.ago(sec(now - since))}前から${closed ? "切れている" : "信号なし"}`);
  return { kind: "away", label: T.state.away, cause, notes };
}
