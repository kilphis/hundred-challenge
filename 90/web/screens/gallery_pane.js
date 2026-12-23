// 全試合ギャラリー(波3)。進行中の全試合を格子に並べ、ゲーム部品を縮小して出す(zoom の一覧のような見方)。
// 観戦ペイン(watch_pane.js)の中に出る。タイルは差分で更新する(DOM は作り直さない)。
// 強調中の1枚(focus = 観戦ペインの選択中)だけ音が出る。他のタイルは ctx.muted() が true でゲーム部品の自鳴りを止める。
import { D, roundName } from "../defs.js";
import { dot, esc } from "../ui.js";
import { createGameSlot } from "./match_pane.js";
import { gridFor } from "../gallery_grid.js";

export function createGalleryPane(el, app, { onZoom, onFocus }) {
  const T = D.text.gallery, tiles = new Map();
  let focus = null, size = "";
  el.classList.add("gl");
  el.style.setProperty("--dw", `${D.gallery.design.w}px`); el.style.setProperty("--dh", `${D.gallery.design.h}px`); el.style.setProperty("--gap", `${D.gallery.gap}px`);

  function layout() {
    const w = el.clientWidth; if (w < 50) return;
    const g = gridFor(w), key = `${g.cols}:${g.tw}`;
    if (key === size) return; size = key;
    el.style.setProperty("--cols", g.cols); el.style.setProperty("--tw", `${g.tw}px`); el.style.setProperty("--k", g.k); el.style.setProperty("--bh", `${g.bh}px`);
  }
  const ro = new ResizeObserver(layout); ro.observe(el);

  function make(id) {
    const t = document.createElement("div");
    t.className = "gt"; t.dataset.id = id;
    t.innerHTML = `<div class="gt-head"><span class="gt-rn"></span><span class="gt-vs"></span><button class="gt-snd" data-snd="1"></button></div><div class="gt-body"><div class="gt-in"></div></div>`;
    const slot = createGameSlot(t.querySelector(".gt-in"), app, { muted: () => id !== focus });
    const tile = { el: t, slot, key: "", on: null };
    tiles.set(id, tile); el.appendChild(t);
    return tile;
  }
  const drop = (id) => { const t = tiles.get(id); t?.slot.clear(); t?.el.remove(); tiles.delete(id); };

  el.addEventListener("click", (e) => {
    const t = e.target.closest(".gt"); if (!t) return;
    if (e.target.closest("[data-snd]")) onFocus(t.dataset.id); else onZoom(t.dataset.id);
  });

  return {
    /** live = 進行中の試合(表示順)。focus = 音を出す1枚 */
    update(st, live, byPid, focusId) {
      focus = focusId; layout();
      for (const id of [...tiles.keys()]) if (!live.some((m) => m.id === id)) drop(id);
      live.forEach((m, i) => {
        const t = tiles.get(m.id) ?? make(m.id), a = byPid.get(m.a.pid), b = byPid.get(m.b.pid);
        const key = `${m.round}|${a?.name}|${b?.name}|${a?.color}|${b?.color}`;
        if (key !== t.key) {
          t.key = key;
          t.el.querySelector(".gt-rn").textContent = roundName(m.round, st.bracket.rounds);
          t.el.querySelector(".gt-vs").innerHTML = `${dot(a)}<span class="gt-nm">${esc(a?.name ?? "?")}</span><b>vs</b>${dot(b)}<span class="gt-nm">${esc(b?.name ?? "?")}</span>`;
        }
        const on = m.id === focus;
        if (on !== t.on) {
          t.on = on; t.el.classList.toggle("on", on);
          const s = t.el.querySelector(".gt-snd"); s.textContent = on ? "🔊" : "🔈"; s.title = on ? T.loud : T.soundHere; s.setAttribute("aria-label", s.title);
        }
        if (el.children[i] !== t.el) el.insertBefore(t.el, el.children[i] ?? null); // 並びが変わったときだけ動かす
        t.slot.update(st, m, null, byPid);
      });
    },
    /** 試合の中身(ゲーム)だけの更新(同じ瞬間の state 待ちをしない) */
    live(st, byPid) { for (const [id, t] of tiles) { const m = st.bracket?.matches.find((x) => x.id === id); if (m?.game) t.slot.update(st, m, null, byPid); } },
    clear() { for (const id of [...tiles.keys()]) drop(id); },
    destroy() { ro.disconnect(); this.clear(); },
    get count() { return tiles.size; },
  };
}
