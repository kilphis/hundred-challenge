// 対戦(6)。上: ラウンド名・相手、中央: ゲーム部品、下: 操作(部品の中)。試合の ID が変わったら部品を作り直す。
import { roundName } from "../defs.js";
import { gameOf } from "../games/index.js";
import { chip } from "../ui.js";
import { otherSide } from "../proto.js";
import { createIdleSlot, idleWhere } from "./idle_slot.js";

export const awayNameOf = (m, byPid) => {
  for (const s of ["a", "b"]) { const p = byPid.get(m[s].pid); if (p?.conn === "away") return p.name; }
  return null;
};

/** 試合 m の GameView を el の中に出す。対戦(自分)と観戦で共用。mySide が null なら観戦 */
export function createGameSlot(el, app, opts = {}) {
  let g = null, id = null, side = null, gid = null, last = null, def = null;
  const slot = {
    update(st, m, mySide, byPid) {
      if (!m) return slot.clear();
      if (id !== m.id || side !== mySide || gid !== st.settings.game) {
        slot.clear();
        def = gameOf(st.settings.game); g = def.create(); id = m.id; side = mySide; gid = st.settings.game;
        g.mount(el, { side: mySide, now: () => app.net.now(), muted: () => !!opts.muted?.(), // muted: ギャラリーで強調していないタイル。ゲーム部品が自分で鳴らす音を止める
          send: (data) => app.net.sendIn(id, { ...data, n: def.normalize(last)?.n ?? 0 }) });
      }
      if (m.game) {
        last = m.game;
        g.update(m.game, { players: { a: byPid.get(m.a.pid), b: byPid.get(m.b.pid) }, awayName: awayNameOf(m, byPid), totalMs: st.settings.moveSec * 1000 });
      }
    },
    clear() { g?.unmount(); g = null; id = null; last = null; el.replaceChildren(); },
    get id() { return id; },
  };
  return slot;
}

export function createMatchPane(el, app) {
  el.innerHTML = `<div class="mp-head"><div class="rn"></div><div class="vsline"></div></div><div class="mp-game"></div><div class="mp-idle"></div>`;
  const slot = createGameSlot(el.querySelector(".mp-game"), app), idle = createIdleSlot(el.querySelector(".mp-idle"), app);
  return {
    slot,
    update(st, m, mySide, byPid) {
      el.querySelector(".rn").textContent = roundName(m.round, st.bracket.rounds);
      el.querySelector(".vsline").innerHTML = `${chip(byPid.get(m[mySide].pid), "me")}<b>VS</b>${chip(byPid.get(m[otherSide(mySide)].pid))}`;
      slot.update(st, m, mySide, byPid);
      idle.update(st, idleWhere({ phase: st.phase, mode: "match", role: st.you?.role, myMatch: m })); // 相手の接続待ちの間だけ出る
    },
    live(st, byPid, mySide) { const m = st.bracket?.matches.find((x) => x.id === slot.id); if (m?.game) slot.update(st, m, mySide, byPid); },
    clear() { slot.clear(); idle.update({}, null); },
    destroy() { slot.clear(); idle.destroy(); },
  };
}
