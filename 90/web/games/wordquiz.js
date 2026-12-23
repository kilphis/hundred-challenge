// 単語クイズの画面側(GameView)。{ mount(el, ctx), update(view, extra), unmount() }
// ctx: { send(data), side: "a"|"b"|null, now() }  extra: { players:{a,b}, awayName, totalMs }
// 入力は {op:"pick", i}(選択肢の番号)。n は呼び出し側(match_pane)が付ける。答え・語の情報は公開まで届かない(view が出さない)。
import { D } from "../defs.js";
import { esc } from "../ui.js";
import { sfx } from "../sfx.js";

const T = D.wordquiz;
const other = (s) => (s === "a" ? "b" : "a");

/** サーバーの view(PROTOCOL.md の match.game)を読む入口。status "done" は「公開中・これで決着」なので、見せ方は revealing と同じ */
export function normalize(v) {
  return v ? { ...v, status: v.status === "done" ? "revealing" : v.status, last: v.status === "done" } : null;
}

export function createWordquiz() {
  let el, ctx, v = null, extra = {}, opt = null, raf = 0, lastTick = -1, shownN = -1, optTimer = 0, wasIntro = null, bandN = -1;
  const $ = (s) => el.querySelector(s);
  const stars = (w, need) => Array.from({ length: need }, (_, i) => (i < w ? "★" : "☆")).join("");

  function mount(root, c) {
    el = root; ctx = c;
    el.innerHTML = `
      <div class="wq">
        <div class="wq-bar"><i></i></div>
        <div class="wq-intro" hidden><b></b></div>
        <div class="wq-row opp"><span class="nm"></span><span class="stars"></span><b class="mp" hidden>${T.text.matchPoint}</b><span class="st"></span></div>
        <div class="wq-card">
          <div class="form"></div><div class="prompt"></div><div class="hint"></div>
          <div class="ans"></div>
        </div>
        <div class="wq-msg"></div>
        <div class="wq-choices"></div>
        <div class="wq-row me"><span class="nm"></span><span class="stars"></span><b class="mp" hidden>${T.text.matchPoint}</b><span class="st"></span></div>
      </div>`;
    el.addEventListener("click", onClick);
    const tick = () => { raf = requestAnimationFrame(tick); drawBar(); };
    tick();
  }

  const mi = () => (ctx.side === "b" ? 1 : 0);
  /** 自分が押した番号(手元の楽観表示 → サーバーの mine の順) */
  const myPick = () => (opt && v && opt.n === v.n ? opt.i : null) ?? v?.mine ?? null;
  /** 出題形式の帯の間(回答はまだ開いていない)。サーバーの startAt で決まるので、再接続しても同じ */
  const inIntro = () => !!(v && v.status === "playing" && v.startAt && ctx.now() < v.startAt);
  const canPick = () => !!(v && ctx.side && v.status === "playing" && !v.paused && !inIntro() && myPick() == null && !v.foul[mi()]);

  function onClick(e) {
    const b = e.target.closest(".wq-ch");
    if (!b || !canPick()) return;
    const i = +b.dataset.i, n = v.n;
    opt = { n, i };
    clearTimeout(optTimer);
    optTimer = setTimeout(() => { if (opt && opt.n === n && v?.n === n && v.mine == null && v.status === "playing" && !v.foul[mi()]) { opt = null; render(); } }, T.optTimeoutMs);
    sfx.play("pick"); sfx.buzz(T.tapBuzzMs);
    ctx.send({ op: "pick", i });
    render();
  }

  function update(view, ex) {
    extra = ex ?? extra;
    const nv = normalize(view);
    if (!nv) return;
    if (!v || nv.n !== v.n) { opt = null; lastTick = -1; }
    if (nv.mine != null || nv.status !== "playing") opt = null;
    v = nv;
    render();
  }

  function setChoices() {
    const box = $(".wq-choices");
    if (box.children.length !== v.choices.length) box.innerHTML = v.choices.map((_, i) => `<button class="wq-ch" data-i="${i}"><span class="k">${"ABCD"[i] ?? i + 1}</span><span class="t"></span></button>`).join("");
    [...box.children].forEach((b, i) => { b.querySelector(".t").textContent = v.choices[i]; });
  }

  function render() {
    if (!v) return;
    const side = ctx.side, ms = side ?? "a", os = other(ms), m = mi(), o = 1 - m;
    const rev = v.status === "revealing", name = (s) => extra.players?.[s]?.name ?? s.toUpperCase();
    const root = $(".wq"); root.dataset.status = v.status; root.dataset.intro = inIntro() ? "1" : "";
    $(".me .nm").textContent = side ? T.text.you : name(ms); $(".opp .nm").textContent = name(os);
    for (const [row, k] of [[".me", m], [".opp", o]]) {
      $(`${row} .stars`).textContent = stars(v.wins[k], v.need);
      $(`${row} .mp`).hidden = !(v.need > 1 && v.wins[k] === v.need - 1);
    }
    $(".opp .st").textContent = !rev && v.foul[o] ? T.text.foul : !rev ? T.text.thinking : "";
    $(".me .st").textContent = side && !rev && v.foul[m] ? T.text.foul : "";
    if (shownN !== v.n + (rev ? 0.5 : 0)) {
      shownN = v.n + (rev ? 0.5 : 0);
      if (rev && v.result !== "timeout") { const row = $(v.result === ms ? ".me" : ".opp"); row.classList.remove("pop"); void row.offsetWidth; row.classList.add("pop"); }
    }
    $(".form").textContent = T.forms[v.form] ?? v.form;
    $(".prompt").textContent = v.prompt; $(".prompt").dataset.form = v.form;
    $(".hint").textContent = v.hint;
    const ans = $(".ans");
    ans.style.visibility = rev && v.word ? "visible" : "hidden"; // 場所は常に確保(公開で選択肢がずれると押し間違える)
    if (rev && v.word) ans.innerHTML = `<b>${esc(v.word.word)}</b> <span>${esc(v.word.pos)}</span> <span>${esc(v.word.ipa)}</span><div>${esc(v.word.ja)}</div>`;
    setChoices();
    const mp = myPick();
    [...$(".wq-choices").children].forEach((b, i) => {
      const bad = mp === i && (rev ? i !== v.answer : v.foul[m]);
      b.className = `wq-ch${rev && i === v.answer ? " good" : ""}${bad ? " bad" : ""}${!rev && mp === i && !bad ? " picked" : ""}${rev && i !== v.answer && !bad ? " dim" : ""}`;
      b.disabled = !canPick();
    });
    $(".wq-msg").textContent = messageOf(rev, side, ms, name);
    showBand();
  }

  /** 帯: 画面中央にポンと出て、少し残って消える。問題ごとに1回(再接続では残りだけ) */
  function showBand() {
    const band = $(".wq-intro"), on = inIntro();
    band.hidden = !on;
    if (!on || bandN === v.n) return;
    bandN = v.n;
    band.firstChild.textContent = T.intro[v.form] ?? "";
    band.style.animationDuration = `${Math.max(200, v.startAt - ctx.now())}ms`;
    band.classList.remove("go"); void band.offsetWidth; band.classList.add("go");
    if (!ctx.muted?.()) { sfx.play("join"); sfx.buzz(T.tapBuzzMs); } // muted = ギャラリーで強調していないタイル
  }

  function messageOf(rev, side, ms, name) {
    if (v.paused) return D.text.paused(extra.awayName ?? "相手", null);
    if (!rev) return side && v.foul[mi()] ? T.text.foulWait : v.voids > 0 ? T.text.voidN(v.voids) : "";
    if (v.result === "timeout") return v.foul[0] && v.foul[1] ? T.text.bothFoul : T.text.timeout;
    const sec = v.ms != null ? (v.ms / 1000).toFixed(1) : "?";
    if (side) return v.result === ms ? T.text.won(sec) : T.text.missed(name(v.result), sec);
    return T.text.first(name(v.result), sec);
  }

  function drawBar() {
    if (!v) return;
    const bar = $(".wq-bar"), fill = bar.firstChild, total = v.totalMs ?? extra.totalMs ?? T.moveMs; // 形式ごとに違うので view の総時間が先
    let left = v.paused ? v.remainMs ?? 0 : v.deadlineAt ? v.deadlineAt - ctx.now() : total;
    if (v.status !== "playing") left = total;
    left = Math.max(0, Math.min(total, left));
    fill.style.transform = `scaleX(${left / total})`;
    const intro = inIntro();
    if (intro !== wasIntro) { wasIntro = intro; render(); } // 帯が消えた瞬間に問題と選択肢を出し、押せるようにする
    const warn = v.status === "playing" && !intro && left < T.warnMs;
    bar.classList.toggle("warn", warn); bar.classList.toggle("paused", !!v.paused);
    const sec = Math.ceil(left / 1000);
    if (warn && ctx.side && !v.paused && sec !== lastTick && myPick() == null) { lastTick = sec; sfx.play("warn"); }
  }

  function unmount() { cancelAnimationFrame(raf); bandN = -1; wasIntro = null; clearTimeout(optTimer); el?.removeEventListener("click", onClick); if (el) el.replaceChildren(); v = null; }
  return { mount, update, unmount };
}
