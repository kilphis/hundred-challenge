// じゃんけんの画面側(GameView)。{ mount(el, ctx), update(view, extra), unmount() }
// ctx: { send(data), side: "a"|"b"|null, now(): サーバー時刻 }  extra: { players:{a,b}, awayName, totalMs }
// 入力は {op:"pick",hand} で選び、{op:"lock"} で確定(2段階)。n は呼び出し側(match_pane)が付ける。相手の手は公開まで届かない。
import { D } from "../defs.js";
import { sfx } from "../sfx.js";

const HANDS = ["rock", "scissors", "paper"];
const other = (s) => (s === "a" ? "b" : "a");

/** サーバーの view(PROTOCOL.md の match.game)を読む入口。status "done" は「公開中・これで決着」なので、見せ方は revealing と同じ */
export function normalize(v) {
  return v ? { ...v, status: v.status === "done" ? "revealing" : v.status, last: v.status === "done" } : null;
}

export function createRps() {
  let el, ctx, v = null, extra = {}, opt = null, raf = 0, revealedN = -1, lastTick = -1;
  const $ = (s) => el.querySelector(s);

  function mount(root, c) {
    el = root; ctx = c;
    el.innerHTML = `
      <div class="rps">
        <div class="rps-bar"><i></i></div>
        <div class="rps-badge" hidden></div>
        <div class="rps-arena">
          <div class="slot top"><div class="who"></div><div class="hand">❓</div><div class="st"></div></div>
          <div class="vs">VS</div>
          <div class="slot bottom"><div class="who"></div><div class="hand">❓</div><div class="st"></div></div>
        </div>
        <div class="rps-msg" hidden></div>
        <div class="rps-ctl">
          <div class="picks">${HANDS.map((h) => `<button class="pick" data-h="${h}"><span>${D.rps.hands[h]}</span><small>${D.rps.handNames[h]}</small></button>`).join("")}</div>
          <button class="lock" disabled>決定</button>
        </div>
      </div>`;
    el.addEventListener("click", onClick);
    const tick = () => { raf = requestAnimationFrame(tick); drawBar(); };
    tick();
  }
  function onClick(e) {
    const pick = e.target.closest(".pick"), lock = e.target.closest(".lock");
    if (!v || !ctx.side || v.status !== "choosing" || v.paused || mineLocked()) return;
    if (pick) { opt = { n: v.n, mine: pick.dataset.h, locked: false }; sfx.play("pick"); ctx.send({ op: "pick", hand: pick.dataset.h }); render(); }
    else if (lock && !lock.disabled) { opt = { ...(opt ?? { n: v.n, mine: v.mine }), locked: true }; sfx.play("lock"); sfx.buzz(25); ctx.send({ op: "lock" }); render(); }
  }
  const mineHand = () => (opt && opt.n === v.n ? opt.mine : null) ?? v.mine;
  const mineLocked = () => !!(v.locked || (opt && opt.n === v.n && opt.locked));

  function update(view, ex) {
    extra = ex ?? extra;
    const nv = normalize(view);
    if (!nv) return;
    if (!v || nv.n !== v.n) { opt = null; if (v && nv.status === "choosing") { lastTick = -1; } }
    if (opt && nv.mine === opt.mine && (nv.locked || !opt.locked)) opt = null;
    v = nv;
    render();
  }

  function render() {
    if (!v) return;
    const side = ctx.side, mineSide = side ?? "a", oppSide = other(mineSide);
    $(".slot.bottom .who").textContent = side ? "あなた" : extra.players?.[mineSide]?.name ?? "A";
    $(".slot.top .who").textContent = extra.players?.[oppSide]?.name ?? "B";
    const rev = v.status === "revealing" && v.hands;
    const top = $(".slot.top"), bot = $(".slot.bottom"), topHand = top.querySelector(".hand"), botHand = bot.querySelector(".hand");
    el.querySelector(".rps").dataset.status = v.status;

    if (rev) {
      const hs = v.hands, mi = mineSide === "a" ? 0 : 1;
      if (revealedN !== v.n) {
        revealedN = v.n;
        topHand.textContent = D.rps.hands[hs[1 - mi]]; botHand.textContent = D.rps.hands[hs[mi]];
        for (const [h, k] of [[topHand, "l"], [botHand, "r"]]) { h.className = "hand"; void h.offsetWidth; h.classList.add(`slam-${k}`); }
        const res = v.result, won = res === mineSide, draw = res === "draw";
        setTimeout(() => {
          topHand.classList.add(draw ? "draw" : (res === oppSide) ? "win" : "lose");
          botHand.classList.add(draw ? "draw" : won ? "win" : "lose");
          if (draw && !ctx.muted?.()) sfx.play("drawgame");
        }, 260);
      }
      const au = v.auto ?? [false, false], mi2 = mineSide === "a" ? 0 : 1;
      top.querySelector(".st").textContent = au[1 - mi2] ? "おまかせ" : ""; bot.querySelector(".st").textContent = au[mi2] ? "おまかせ" : "";
    } else {
      const mh = mineHand();
      botHand.className = "hand"; topHand.className = "hand";
      botHand.textContent = side ? (mh ? D.rps.hands[mh] : "❓") : "❓";
      const oppLocked = v.oppLocked;
      topHand.textContent = oppLocked ? "🙈" : "❓";
      topHand.classList.toggle("thinking", !oppLocked); topHand.classList.toggle("ready", !!oppLocked);
      botHand.classList.toggle("thinking", !(mineLocked() || !side));
      top.querySelector(".st").textContent = oppLocked ? "決定ずみ!" : "考え中…";
      bot.querySelector(".st").textContent = side ? (mineLocked() ? "決定ずみ。相手を待っています" : mh ? "「決定」でかくてい" : "手を選んでね") : (v.locked ? "決定ずみ!" : "考え中…");
    }
    const mi3 = mineSide === "a" ? 0 : 1;
    $(".vs").textContent = v.need > 1 && v.wins ? `${v.wins[mi3]} - ${v.wins[1 - mi3]}` : "VS";
    const badge = $(".rps-badge");
    badge.hidden = !(v.drawCount > 0);
    badge.textContent = D.text.drawN(v.drawCount);
    const ctl = $(".rps-ctl");
    ctl.hidden = !side;
    const can = side && v.status === "choosing" && !v.paused && !mineLocked();
    ctl.querySelectorAll(".pick").forEach((b) => { b.disabled = !can; b.classList.toggle("on", b.dataset.h === mineHand()); });
    $(".lock").disabled = !(can && mineHand());
    const msg = $(".rps-msg");
    msg.hidden = !v.paused;
    msg.textContent = v.paused ? D.text.paused(extra.awayName ?? "相手", null) : "";
  }

  function drawBar() {
    if (!v) return;
    const bar = $(".rps-bar"), fill = bar.firstChild, total = extra.totalMs ?? D.rps.moveMs;
    let left = v.paused ? v.remainMs ?? 0 : v.deadlineAt ? v.deadlineAt - ctx.now() : total;
    if (v.status !== "choosing") left = total;
    left = Math.max(0, Math.min(total, left));
    fill.style.transform = `scaleX(${left / total})`;
    bar.classList.toggle("warn", v.status === "choosing" && left < D.rps.warnMs);
    bar.classList.toggle("paused", !!v.paused);
    const sec = Math.ceil(left / 1000);
    if (v.status === "choosing" && ctx.side && !v.paused && left < D.rps.warnMs && sec !== lastTick && !mineLocked()) { lastTick = sec; sfx.play("warn"); }
  }

  function unmount() { cancelAnimationFrame(raf); el?.removeEventListener("click", onClick); if (el) el.replaceChildren(); v = null; }
  return { mount, update, unmount };
}
