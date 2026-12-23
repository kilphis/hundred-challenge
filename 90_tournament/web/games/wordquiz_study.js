// 単語クイズの「待ち時間の単語学習」(GameDef の idle)。枠(idle_slot)が mount(el, ctx) で渡す。
// ctx = { send(data), on(type, fn) /* off を返す */, st() }。{"t":"study"} を送ると {"t":"study","cards":[{word,pos,ja,def}]} が返る(PROTOCOL.md)。
// タップで「語だけ ⇄ 意味つき」、「次へ」で次のカード。同じ語が続かない。カードが尽きそうなら取り直す。
import { D } from "../defs.js";
import { esc } from "../ui.js";

const T = D.wordquiz.study;

export const idle = {
  mount(el, ctx) {
    let dead = false, queue = [], cur = null, flipped = false, asked = false, fetchedAt = 0, last = "";
    const off = ctx.on("study", (m) => {
      if (dead) return; // off を返さない on でも、destroy のあとは何もしない
      asked = false; fetchedAt = Date.now();
      queue.push(...(m.cards ?? []).filter((c) => c && c.word));
      if (!cur) take(); else render();
    });
    const ask = () => { if (asked) return; asked = true; ctx.send({ t: "study" }); };
    /** 次のカードを取る。直前と同じ語は飛ばす。古い先読みは捨てる */
    function take() {
      if (Date.now() - fetchedAt > T.ttlMs) queue = [];
      let i = queue.findIndex((c) => c.word !== last);
      if (i < 0) i = queue.length ? 0 : -1;
      cur = i < 0 ? null : queue.splice(i, 1)[0];
      if (cur) last = cur.word;
      flipped = false;
      if (queue.length < 2) ask();
      render();
    }
    function render() {
      if (!cur) { el.innerHTML = `<div class="wqs"><div class="wqs-title">${esc(T.title)}</div><div class="wqs-card"><div class="wqs-hint">${esc(asked ? T.loading : T.empty)}</div></div></div>`; return; }
      const front = `<div class="wqs-word">${esc(cur.word)}</div><div class="wqs-pos">${esc(cur.pos)}</div><div class="wqs-hint">${esc(T.flip)}</div>`;
      const back = `<div class="wqs-word">${esc(cur.word)}</div><div class="wqs-pos">${esc(cur.pos)}</div><div class="wqs-ja">${esc(cur.ja)}</div>${cur.def ? `<div class="wqs-def">${esc(cur.def)}</div>` : ""}<div class="wqs-hint">${esc(T.back)}</div>`;
      el.innerHTML = `<div class="wqs"><div class="wqs-title">${esc(T.title)}</div><button class="wqs-card" data-a="flip">${flipped ? back : front}</button><button class="wqs-next" data-a="next">${esc(T.next)}</button></div>`;
    }
    const onClick = (e) => {
      const a = e.target.closest("[data-a]")?.dataset.a;
      if (a === "flip") { flipped = !flipped; render(); } else if (a === "next") take();
    };
    el.addEventListener("click", onClick);
    render(); ask();
    return { update() {}, destroy() { dead = true; if (typeof off === "function") off(); el.removeEventListener("click", onClick); queue = []; el.innerHTML = ""; } };
  },
};
