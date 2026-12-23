// 観戦(7)。いま進んでいる試合を選んで、そのライブを見る。後出しは見えない(公開まで手は届かない)。
// 「全試合」ボタンで、進行中の全試合を格子に並べるギャラリー(gallery_pane.js)に切り替わる。大画面(route.screen)は最初からギャラリー。
import { D, roundName } from "../defs.js";
import { dot } from "../ui.js";
import { createGameSlot } from "./match_pane.js";
import { createGalleryPane } from "./gallery_pane.js";

export function createWatchPane(el, app) {
  el.innerHTML = `<div class="wp-tabs"></div><div class="wp-band" hidden><b class="wp-badge"></b><span class="wp-title"></span></div><div class="wp-grid" hidden></div><div class="wp-game"></div><div class="wp-empty" hidden>試合のはじまりを待っています</div>`;
  const slot = createGameSlot(el.querySelector(".wp-game"), app);
  const refresh = () => app.screens.board?.refresh();
  const grid = createGalleryPane(el.querySelector(".wp-grid"), app, {
    onZoom(id) { pane.select(id); gallery = false; tabsKey = ""; refresh(); }, // タイルのタップ → その1試合を大きく
    onFocus(id) { pane.select(id); refresh(); }, // 🔈 → ギャラリーのまま、音をその試合に
  });
  let sel = null, tabsKey = "", gallery = !!app.route.screen, gal = false;
  const pane = {
    slot,
    select(id) { sel = id; app.net.follow(id); },
    get selected() { return sel; },
    /** いまギャラリーを出しているか(board が盤面の隠し方を変える) */
    get gallery() { return gal; },
    update(st, byPid) {
      const live = (st.bracket?.matches ?? []).filter((m) => m.state === "playing");
      if (!live.some((m) => m.id === sel)) sel = live[0]?.id ?? null;
      gal = gallery && live.length >= 2;
      const key = live.map((m) => m.id).join() + sel + gal;
      if (key !== tabsKey) {
        tabsKey = key;
        el.querySelector(".wp-tabs").innerHTML = (live.length >= 2 ? `<button class="wtab wgal ${gal ? "on" : ""}" data-gal="1">${gal ? D.text.gallery.single : D.text.gallery.btn}</button>` : "")
          + live.map((m) => `<button class="wtab ${!gal && m.id === sel ? "on" : ""}" data-id="${m.id}">${dot(byPid.get(m.a.pid))}<b>vs</b>${dot(byPid.get(m.b.pid))}</button>`).join("");
      }
      const m = live.find((x) => x.id === sel);
      el.querySelector(".wp-empty").hidden = !!m;
      el.querySelector(".wp-grid").hidden = !gal; el.querySelector(".wp-game").hidden = gal;
      el.querySelector(".wp-band").hidden = !m || gal; el.querySelector(".wp-badge").textContent = D.text.watching;
      el.querySelector(".wp-title").textContent = m ? `${roundName(m.round, st.bracket.rounds)} · ${byPid.get(m.a.pid)?.name ?? "?"} vs ${byPid.get(m.b.pid)?.name ?? "?"}` : "";
      if (gal) { slot.clear(); grid.update(st, live, byPid, sel); } else { grid.clear(); slot.update(st, m, null, byPid); }
    },
    live(st, byPid) {
      if (gal) return grid.live(st, byPid);
      const m = st.bracket?.matches.find((x) => x.id === slot.id); if (m?.game) slot.update(st, m, null, byPid);
    },
    destroy() { slot.clear(); grid.destroy(); },
  };
  el.querySelector(".wp-tabs").addEventListener("click", (e) => {
    const b = e.target.closest(".wtab"); if (!b) return;
    if (b.dataset.gal) gallery = !gallery; else { pane.select(b.dataset.id); gallery = false; }
    tabsKey = ""; refresh();
  });
  return pane;
}
