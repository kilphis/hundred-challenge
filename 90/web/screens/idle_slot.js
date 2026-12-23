// 待機スロット(波2)。ひま時間(勝ち抜け待機・通信待ち・ロビー)に、ゲームの `idle` 部品(単語学習など)を小さなカードで出す。
// 契約: games/index.js の GameDef の任意の `idle` = { mount(el, ctx) → { update(st), destroy() } }。
//       ctx = { send(data), on(type, fn) → off(), st() }。`idle` が無いゲームは何も出さない(場所も残さない)。
// 出す条件は idleWhere(純関数)で決める。試合の最中・観戦中・敗退者・結果画面には出さない(答えが見えてしまうため)。
import { D } from "../defs.js";
import { gameOf } from "../games/index.js";
import { idleWhere } from "../idle_where.js";
export { idleWhere };

export function createIdleSlot(el, app) {
  el.classList.add("idle-host");
  el.hidden = true;
  let where = null, gid = null, inst = null, closed = false, offs = [], body = null;
  const T = D.text.idle;

  const stNow = () => app.pend ?? app.st;
  // net.on は外せない(net を返す)ので、フラグで止めて、破棄のあとは届かないようにする
  const ctxOf = () => ({
    send: (data) => app.net?.send?.(data),
    on(type, fn) { let live = true; app.net?.on(type, (...a) => live && fn(...a)); const off = () => { live = false; }; offs.push(off); return off; },
    st: stNow,
  });
  function drop() { offs.splice(0).forEach((f) => f()); inst?.destroy?.(); inst = null; gid = null; el.replaceChildren(); el.hidden = true; }

  function mount(idle, game) {
    el.innerHTML = `<div class="idle"><div class="idle-head"><b>${T.title}</b><button class="idle-x" aria-label="${T.close}" title="${T.close}">×</button></div><div class="idle-body"></div></div>`;
    body = el.querySelector(".idle-body");
    el.querySelector(".idle-x").addEventListener("click", () => { closed = true; drop(); });
    inst = idle.mount(body, ctxOf()); gid = game; el.hidden = false;
  }

  return {
    /** where は idleWhere の結果("lobby" | "bracket" | "paused" | null)。場所が変わるまで、閉じたカードは出し直さない */
    update(st, w) {
      if (w !== where) { where = w; closed = false; if (inst) drop(); }
      if (!w || closed) return;
      const game = st.settings?.game, idle = gameOf(game).idle;
      if (!idle) return inst && drop();
      if (inst && gid !== game) drop();
      if (!inst) mount(idle, game);
      inst?.update?.(st);
    },
    destroy: drop,
    get shown() { return !!inst; },
  };
}
