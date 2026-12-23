// 演出キュー。サーバーの cue を積んで順に再生する。再生中は state を反映しない(止めておく)。
// 見逃した cue(seq が floor 以下・古すぎる・タブが裏)は再生せず、state にそろえるだけ。
import { D } from "./defs.js";
import { settings } from "./settings.js";

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

/**
 * opts: { scenes: {type: async (cue, ctx)}, ctx: () => 場面に渡す道具, now(): サーバー時刻, onIdle(): キューが空になった, onSkip() }
 */
export function createCuePlayer(opts) {
  const q = [];
  let running = false, skipping = false, skipResolve = null;
  const P = {
    floor: 0, // これ以下の seq の cue は、すでに state に入っている
    get busy() { return running || q.length > 0; },
    get rate() { return skipping || !settings.motion ? D.cue.fastRate : 1; },
    clear() { q.length = 0; },
    push(c) {
      if (c.seq != null && c.seq <= P.floor) return false;
      if (c.at != null && opts.now && opts.now() - c.at > D.cue.staleMs) return false;
      if (document.hidden || !opts.scenes[c.type]) return false;
      q.push(c);
      while (q.length > D.cue.maxQueue) q.shift();
      if (!running) run();
      return true;
    },
    /** ホストの「演出スキップ」: いま流れているものも、待っているものも打ち切る */
    skip() {
      q.length = 0;
      if (running) { skipping = true; opts.onSkip?.(); skipResolve?.(); }
    },
  };
  async function run() {
    running = true;
    while (q.length) {
      const c = q.shift(), t0 = performance.now();
      const skipP = new Promise((r) => (skipResolve = r));
      try {
        const cx = Object.create(opts.ctx()); // getter(bv など)は場面の中で読み直せるように、写さず継ぐ
        cx.rate = P.rate;
        await Promise.race([opts.scenes[c.type](c, cx), skipP, sleep(D.cue.timeoutMs)]);
        const rest = (D.cue.hold[c.type] ?? 600) * P.rate - (performance.now() - t0);
        if (rest > 0 && !skipping) await Promise.race([sleep(rest), skipP]);
      } catch (e) { console.warn("cue failed", c, e); }
    }
    running = false; skipping = false; skipResolve = null;
    opts.onIdle?.();
  }
  return P;
}

/** 画面いっぱいの大きな文字(ラウンド名・勝ち負け・優勝)。ms 後に消えて解決する */
export function createBanner(layer) {
  return function banner(text, { sub = "", kind = "", ms = 1400, rate = 1 } = {}) {
    const el = document.createElement("div");
    el.className = `banner ${kind}`;
    el.innerHTML = `<b></b><small></small>`;
    el.firstChild.textContent = text; el.lastChild.textContent = sub;
    el.style.animationDuration = `${ms * rate}ms`;
    layer.appendChild(el);
    return sleep(ms * rate).then(() => el.remove());
  };
}
export { sleep };
