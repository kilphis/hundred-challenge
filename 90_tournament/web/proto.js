// サーバーの形(PROTOCOL.md)を、画面の中で使う形にそろえる。通信の約束を知っているのはここと net.js だけ。
// 勝者・次の枠の side は 0/1 → "a"/"b"。people には conn("online"|"away")と、settings には winsNeeded を足す。
const sideName = (v) => (v === 0 ? "a" : v === 1 ? "b" : v ?? null);

export function adaptState(st) {
  if (st.bracket) {
    for (const m of st.bracket.matches) {
      m.winner = sideName(m.winner);
      if (m.next) m.next.side = sideName(m.next.side);
    }
  }
  for (const p of st.people ?? []) p.conn = p.away ? "away" : "online";
  if (st.settings) st.settings.winsNeeded = st.settings.need;
  return st;
}

/** この部屋の中で、自分(pid)が選手として居る試合の側 "a"|"b"。居なければ null */
export const sideOf = (m, pid) => (m.a.pid === pid ? "a" : m.b.pid === pid ? "b" : null);
export const otherSide = (s) => (s === "a" ? "b" : "a");
