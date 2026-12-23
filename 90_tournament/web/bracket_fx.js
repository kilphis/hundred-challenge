// 表の上の演出部品。どれも Promise を返す(終わったら解決)。見た目の数値は defs.js の D.cue。
import { D } from "./defs.js";
import { svgEl } from "./bracket_view.js";

const play = (el, frames, opt) => { const a = el.animate(frames, { fill: "both", ...opt }); return { a, done: a.finished.catch(() => {}) }; };
const rnd = (a, b) => a + Math.random() * (b - a);

/** 抽選: 席 k に札が上から落ちてきて弾む */
export function fallIn(bv, k, pid, delay, rate = 1) {
  const g = bv.putLeaf(k, pid), f = D.cue.fall;
  const dur = f.durMs * rate;
  return play(g.firstChild, [
    { transform: `translateY(${-f.fromY}px) scale(.6)`, opacity: 0 },
    { transform: "translateY(0) scale(1.18,.8)", opacity: 1, offset: 0.55 },
    { transform: "translateY(-16px) scale(.93,1.1)", opacity: 1, offset: 0.76 },
    { transform: "translateY(0) scale(1.05,.96)", offset: 0.9 },
    { transform: "none" },
  ], { duration: dur, delay: delay * rate, easing: "cubic-bezier(.3,.7,.4,1)" }).done;
}

/** 勝ち上がり: 札(pid)が from から to へ、跳ねながら飛ぶ。着いたら ghost を消す */
export async function fly(bv, pid, from, to, rate = 1) {
  const g = bv.ghost(pid, from), pop = g.firstChild, dur = D.cue.fly.durMs * rate;
  const dx = to.x - from.x, dy = to.y - from.y;
  play(pop, [{ transform: "scale(1)" }, { transform: "scale(1.35)", offset: 0.4 }, { transform: "scale(1)" }], { duration: dur, easing: "ease-in-out" });
  const t0 = performance.now();
  await new Promise((res) => {
    const step = (now) => {
      const k = Math.min(1, (now - t0) / dur), e = k < 0.5 ? 2 * k * k : 1 - (-2 * k + 2) ** 2 / 2;
      g.setAttribute("transform", `translate(${from.x + dx * e} ${from.y + dy * e - Math.sin(Math.PI * e) * D.cue.fly.arc})`);
      k < 1 ? requestAnimationFrame(step) : res();
    };
    requestAnimationFrame(step);
  });
  g.remove();
}

/** 負けた札: ぷるぷる揺れて、傾いて沈む。後始末(cancel)は次の描画のあと */
export function loseShake(bv, key, rate = 1) {
  const g = bv.cardEl(key); if (!g) return Promise.resolve();
  const { a, done } = play(g.firstChild, [
    { transform: "rotate(0)" }, { transform: "rotate(-14deg) translateY(2px)" }, { transform: "rotate(12deg)" },
    { transform: "rotate(-10deg)" }, { transform: "rotate(8deg) translateY(6px)" }, { transform: "rotate(-4deg) translateY(10px) scale(.92)" },
  ], { duration: D.cue.shake.durMs * rate, easing: "ease-in-out" });
  bv.afterPaint(() => requestAnimationFrame(() => a.cancel()));
  return done;
}

/** 勝った札: ぴょんと跳ねる */
export function winHop(bv, key, rate = 1) {
  const g = bv.cardEl(key); if (!g) return Promise.resolve();
  return play(g.firstChild, [
    { transform: "translateY(0) scale(1)" }, { transform: "translateY(-26px) scale(1.2,.92)", offset: 0.4 },
    { transform: "translateY(0) scale(.94,1.08)", offset: 0.7 }, { transform: "none" },
  ], { duration: 560 * rate, easing: "ease-out" }).done;
}

/** 広がる輪 */
export function ring(bv, pos, color = "#ffb300", rate = 1) {
  const c = svgEl("circle", { cx: pos.x, cy: pos.y, r: D.card.r, class: "fx-ring", stroke: color }, bv.gFx);
  return play(c, [{ transform: "scale(.8)", opacity: 0.9 }, { transform: "scale(3.2)", opacity: 0 }], { duration: 750 * rate, easing: "ease-out" }).done.then(() => c.remove());
}

/** 紙吹雪(pos を中心に n 片) */
export function confetti(bv, pos, n = D.cue.confetti.n, rate = 1) {
  const jobs = [];
  for (let i = 0; i < n; i++) {
    const col = D.palette[(Math.random() * D.palette.length) | 0];
    const sh = Math.random() < 0.5
      ? svgEl("rect", { x: -4, y: -2, width: 8, height: 5, fill: col, class: "fx-bit" }, bv.gFx)
      : svgEl("circle", { r: 3.4, fill: col, class: "fx-bit" }, bv.gFx);
    sh.setAttribute("transform", `translate(${pos.x} ${pos.y})`);
    const vx = rnd(-170, 170), vy = rnd(-260, -90), rot = rnd(-540, 540), dur = D.cue.confetti.durMs * rnd(0.7, 1.2) * rate;
    jobs.push(play(sh, [
      { transform: "translate(0,0) rotate(0)", opacity: 1 },
      { transform: `translate(${vx * 0.6}px,${vy}px) rotate(${rot / 2}deg)`, opacity: 1, offset: 0.4 },
      { transform: `translate(${vx}px,${vy + 340}px) rotate(${rot}deg)`, opacity: 0 },
    ], { duration: dur, easing: "ease-out" }).done.then(() => sh.remove()));
  }
  return Promise.all(jobs);
}

/** 全部の札が順にぴょんぴょん(優勝・大盛り上がり) */
export function bounceAll(bv, rate = 1) {
  const jobs = [];
  [...bv.cards.values()].forEach(({ g }, i) => {
    jobs.push(play(g.firstChild, [
      { transform: "translateY(0)" }, { transform: "translateY(-22px) rotate(-6deg)", offset: 0.35 },
      { transform: "translateY(0) rotate(4deg)", offset: 0.7 }, { transform: "none" },
    ], { duration: 640 * rate, delay: (i % 8) * 70 * rate, iterations: 2, easing: "ease-in-out" }).done);
  });
  return Promise.all(jobs);
}

/** 優勝の札だけ大きく弾む */
export function champPop(bv, rate = 1) {
  const g = bv.cardEl("champ"); if (!g) return Promise.resolve();
  return play(g.firstChild, [
    { transform: "scale(.2) rotate(-30deg)", opacity: 0 }, { transform: "scale(1.5) rotate(10deg)", opacity: 1, offset: 0.5 },
    { transform: "scale(.9) rotate(-4deg)", offset: 0.75 }, { transform: "scale(1.15)", offset: 0.9 }, { transform: "none" },
  ], { duration: 1100 * rate, easing: "ease-out" }).done;
}

