// メイクテンの画面側(GameView)。{ mount(el, ctx), update(view, extra), unmount() }
// ctx: { send(data), side: "a"|"b"|null, now(): サーバー時刻 }  extra: { players:{a,b}, awayName, totalMs }
// 入力は札2枚+演算子1つを順不同に選んで合体(make10_logic.tapToken)。合体の記録 merges を持ち、変わるたびに全記録 {op:"steps"} を送る(冪等)。
// 上には魔法使いの対戦場面(make10_scene.js の createScene。表示専用・場面担当の持ち物)を置く。無ければ従来の表示のまま。
// 札は replay(nums, merges) から作る。サーバーの view は「相手の合体の回数」と公開後の式しか持たない(答えは届かない)。
import { D } from "../defs.js";
import { sfx } from "../sfx.js";
import { chip } from "../ui.js";
import { replay, show, isTen, tapToken, emptySel, symbolOf } from "./make10_logic.js";

const T = D.make10, TX = T.text;
const other = (s) => (s === "a" ? "b" : "a");
const idxOf = (s) => (s === "a" ? 0 : 1);

/** サーバーの view を読む入口。status "done" は「公開中・これで決着」なので、見せ方は revealing と同じ */
export function normalize(v) {
  return v ? { ...v, status: v.status === "done" ? "revealing" : v.status, last: v.status === "done" } : null;
}

export function createMake10() {
  let el, ctx, v = null, extra = {}, raf = 0, lastTick = -1;
  let localN = -1, merges = [], sel = emptySel(), pending = false, popLast = false, prog = [0, 0];
  let scene = null, raw = null, dead = false;
  let passAt = 0, bad = "", badTimer = 0, passTimer = 0;
  const $ = (s) => el.querySelector(s);

  function mount(root, c) {
    el = root; ctx = c;
    el.innerHTML = `
      <div class="m10">
        <div class="m10-scene"></div>
        <div class="m10-bar"><i></i></div>
        <div class="m10-score" hidden></div>
        <div class="m10-opps"></div>
        <div class="m10-stage">
          <div class="m10-cards"></div>
          <div class="m10-reveal" hidden></div>
        </div>
        <div class="m10-expr"></div>
        <div class="m10-msg"></div>
        <div class="m10-ctl">
          <div class="m10-ops">${T.ops.map(([o, s]) => `<button class="m10-op" data-o="${o}">${s}</button>`).join("")}</div>
          <div class="m10-sub"><button data-a="undo">1つ戻す</button><button data-a="reset">最初から</button><button data-a="pass">あきらめる</button></div>
        </div>
      </div>`;
    el.addEventListener("click", onClick);
    // 場面は後から読み込む(ファイルが無い間・読み込めない間は何も出さない)
    import("./make10_scene.js").then((m) => {
      if (dead || scene) return;
      scene = m.createScene($(".m10-scene"), { side: ctx.side });
      if (raw) scene.update(raw, sceneInfo());
      render();
    }).catch(() => {});
    const tick = () => { raf = requestAnimationFrame(tick); drawBar(); };
    tick();
  }

  /** 中身が変わったときだけ書き換える(書き換えると CSS のアニメーションが最初からやり直しになる) */
  const setHtml = (node, html) => { if (node.dataset.h !== html) { node.dataset.h = html; node.innerHTML = html; } };
  const sceneInfo = () => ({ names: [extra.players?.a?.name ?? "A", extra.players?.b?.name ?? "B"] });
  const myIdx = () => (ctx.side ? idxOf(ctx.side) : 0);
  const cards = () => (v ? replay(v.nums, merges) ?? v.nums.map((n) => ({ n, d: 1 })) : []);
  const canAct = () => !!(v && ctx.side && v.status === "playing" && !v.paused && !pending && !v.passed?.[myIdx()]);
  const sendSteps = () => ctx.send({ op: "steps", steps: merges.map(({ a, o, b }) => ({ a, o, b })) });
  function flash(msg) { bad = msg; clearTimeout(badTimer); badTimer = setTimeout(() => { bad = ""; render(); }, T.badMs); }

  function onClick(e) {
    if (!canAct()) return;
    const card = e.target.closest(".m10-card"), op = e.target.closest(".m10-op"), act = e.target.closest("[data-a]");
    if (card || op) {
      const r = tapToken(sel, card ? { k: "num", i: +card.dataset.i } : { k: "op", o: op.dataset.o });
      sel = r.sel; sfx.play("pick");
      if (r.merge) {
        if (!replay(v.nums, [...merges, r.merge])) { flash(TX.zero); sfx.play("warn"); sfx.buzz(60); }
        else { merges = [...merges, r.merge]; popLast = true; sfx.play("lock"); sfx.buzz(15); pending = isTen(cards()); sendSteps(); }
      }
    } else if (act) {
      const a = act.dataset.a;
      if (a === "undo" && merges.length) { merges = merges.slice(0, -1); sel = emptySel(); sendSteps(); }
      else if (a === "reset" && merges.length) { merges = []; sel = emptySel(); sendSteps(); }
      else if (a === "pass") {
        if (passAt && Date.now() - passAt < T.passConfirmMs) { passAt = 0; ctx.send({ op: "pass" }); }
        else { passAt = Date.now(); clearTimeout(passTimer); passTimer = setTimeout(() => { passAt = 0; render(); }, T.passConfirmMs); }
      }
    }
    render();
  }

  function update(view, ex) {
    extra = ex ?? extra;
    const nv = normalize(view);
    if (!nv) return;
    if (nv.n !== localN) { // 新しい問題(または再接続の最初): 手元を作り直す。サーバーの記録があればそこから戻す
      localN = nv.n; merges = nv.mine ?? []; sel = emptySel(); pending = false; popLast = false; passAt = 0; bad = ""; lastTick = -1;
      prog = [...nv.progress]; // 問題が替わった直後は音を鳴らさない
      pending = !!ctx.side && nv.status === "playing" && isTen(replay(nv.nums, merges) ?? []);
    }
    const old = prog; prog = [...nv.progress];
    v = nv; raw = view;
    scene?.update(raw, sceneInfo()); // 場面は表示専用。サーバーの view をそのまま渡す
    if (ctx.muted?.()) { /* ギャラリーで強調していないタイル: 音なし */ }
    else if (ctx.side) { const o = idxOf(other(ctx.side)); if (prog[o] > old[o]) sfx.play("tick"); }
    else if (prog[0] > old[0] || prog[1] > old[1]) sfx.play("tick");
    render(old);
  }

  const dots = (k, grow) => `<span class="m10-dots">${[0, 1, 2].map((i) => `<i class="${i < k ? "on" : ""} ${grow && i === k - 1 ? "pop" : ""}"></i>`).join("")}</span>`;
  const cardHtml = (f, i, n, s) => {
    const ord = sel.nums.indexOf(i);
    const body = f.d === 1 ? `${f.n}` : `<span class="fr"><b>${f.n}</b><b>${f.d}</b></span>`;
    return `<button class="m10-card ${ord >= 0 ? "sel" : ""} ${popLast && i === n - 1 && n < v.nums.length ? "new" : ""}" data-i="${i}" ${s ? "" : "disabled"}>${ord >= 0 ? `<em>${ord + 1}</em>` : ""}${body}</button>`;
  };

  function render(old = prog) {
    if (!v) return;
    const side = ctx.side, players = extra.players ?? {}, rev = v.status === "revealing";
    el.querySelector(".m10").dataset.status = v.status;
    // 相手の進み具合(観戦は両方)。式・途中の数は届かない。合体した回数だけ
    const sides = side ? [other(side)] : ["a", "b"];
    setHtml($(".m10-opps"), sides.map((s) => {
      const i = idxOf(s), st = v.passed?.[i] ? TX.passed : rev ? "" : TX.thinking;
      return `<div class="m10-opp">${chip(players[s])}<small class="lb">合体</small>${dots(v.progress[i], v.progress[i] > old[i])}<span class="st">${st}</span></div>`;
    }).join(""));
    // 勝ち数(3問先取なら ★★☆)。丸(合体した回数)とは別
    const sc = $(".m10-score"), stars = (k) => "★".repeat(Math.min(k, v.need)) + "☆".repeat(Math.max(0, v.need - k));
    sc.hidden = !(v.need > 1) || !!scene; // 場面があれば HP は場面が見せる
    if (v.need > 1 && !scene) {
      const me = side ? idxOf(side) : 0, nm = (s) => (side && s === side ? "あなた" : players[s]?.name ?? s.toUpperCase());
      const left = side ?? "a", right = other(left);
      setHtml(sc, `<span><em>${nm(left)}</em> <u>${stars(v.wins[idxOf(left)])}</u></span><b>${v.need}問先取</b><span><u>${stars(v.wins[idxOf(right)])}</u> <em>${nm(right)}</em></span>`);
    }
    // 札
    const cs = cards(), acting = canAct();
    $(".m10-cards").dataset.count = cs.length;
    setHtml($(".m10-cards"), cs.map((f, i) => cardHtml(f, i, cs.length, acting)).join(""));
    popLast = false;
    // 選びかけの式
    const L = sel.nums[0] != null ? show(cs[sel.nums[0]]) : "?", R = sel.nums[1] != null ? show(cs[sel.nums[1]]) : "?";
    $(".m10-expr").textContent = side && acting ? (sel.nums.length || sel.op ? `${L} ${sel.op ? symbolOf(sel.op) : "?"} ${R}` : "札を2枚と演算子を選んでね") : "";
    // メッセージ
    const last = cs.length === 1 && merges.length === v.nums.length - 1;
    const msg = $(".m10-msg");
    msg.textContent = v.paused ? D.text.paused(extra.awayName ?? "相手", null) : bad || (pending && !rev ? TX.pending : last && !isTen(cs) && side ? TX.wrong(show(cs[0])) : v.passed?.[myIdx()] && side ? TX.passed : "");
    msg.classList.toggle("ok", pending && !rev && !bad);
    // 操作欄
    const ctl = $(".m10-ctl");
    ctl.hidden = !side;
    ctl.querySelectorAll(".m10-op").forEach((b) => { b.disabled = !acting; b.classList.toggle("on", b.dataset.o === sel.op); });
    ctl.querySelector('[data-a="undo"]').disabled = !acting || !merges.length;
    ctl.querySelector('[data-a="reset"]').disabled = !acting || !merges.length;
    const pass = ctl.querySelector('[data-a="pass"]');
    pass.disabled = !acting; pass.textContent = passAt ? "本当に?" : "あきらめる"; pass.classList.toggle("arm", !!passAt);
    renderReveal(rev, side, players);
  }

  function renderReveal(rev, side, players) {
    const box = $(".m10-reveal");
    box.hidden = !rev;
    if (!rev) { el.querySelector(".m10").dataset.hit = "0"; return; }
    const r = v.result, mineWon = side && r === side, timeout = r === "timeout";
    const who = timeout ? "" : players[r]?.name ?? r.toUpperCase();
    const big = timeout ? TX.timeout : side ? (mineWon ? "10!" : TX.missed) : `${who} が 10!`;
    box.className = `m10-reveal ${timeout ? "timeout" : side ? (mineWon ? "win mine" : "lose") : "win"}`;
    el.querySelector(".m10").dataset.hit = mineWon ? "1" : "0"; // 勝ったら 10 が上の相手へ飛び、相手の行が揺れる
    setHtml(box, `<b>${big}</b><span>${timeout ? "答えの一例" : side && !mineWon ? `${who} の式` : ""}</span><code>${v.expr ?? ""} = 10</code>`);
  }

  function drawBar() {
    if (!v) return;
    const bar = $(".m10-bar"), fill = bar.firstChild, total = extra.totalMs ?? v.totalMs ?? T.moveMs;
    let left = v.paused ? v.remainMs ?? 0 : v.deadlineAt ? v.deadlineAt - ctx.now() : total;
    if (v.status !== "playing") left = total;
    left = Math.max(0, Math.min(total, left));
    fill.style.transform = `scaleX(${left / total})`;
    bar.classList.toggle("warn", v.status === "playing" && left < T.warnMs);
    bar.classList.toggle("paused", !!v.paused);
    const sec = Math.ceil(left / 1000);
    if (v.status === "playing" && ctx.side && !v.paused && left < T.warnMs && sec !== lastTick) { lastTick = sec; sfx.play("warn"); }
  }

  function unmount() {
    dead = true; cancelAnimationFrame(raf); scene?.destroy(); scene = null; clearTimeout(badTimer); clearTimeout(passTimer);
    el?.removeEventListener("click", onClick); if (el) el.replaceChildren(); v = null;
  }
  return { mount, update, unmount };
}
