// 表(5)・対戦(6)・観戦(7)・結果(9)・大画面(8)を1つの画面にまとめる。表(SVG)は作り直さず、周りの枠だけ切り替える。
import { D, roundName } from "../defs.js";
import { settings } from "../settings.js";
import { diagnose } from "../diag.js";
import { createBracketView } from "../bracket_view.js";
import { nextMatchOf } from "../layout.js";
import { byPid as mapPid, esc } from "../ui.js";
import { sideOf, otherSide } from "../proto.js";
import { createMatchPane } from "./match_pane.js";
import { createWatchPane } from "./watch_pane.js";
import { createResultPane } from "./result_pane.js";
import { createIdleSlot, idleWhere } from "./idle_slot.js";

export function createBoard(el, app) {
  el.innerHTML = `
    <div class="board" data-mode="bracket">
      <div class="hud"><div class="h1"></div><div class="h2"></div><button class="peek-close" hidden>観戦をとじる</button><button class="hostbtn" data-a="host" hidden>進行</button></div>
      <div class="bv-wrap"></div>
      <div class="pane watch-pane" hidden></div>
      <div class="pane match-pane" hidden></div>
      <div class="pane result-pane" hidden></div>
      <div class="hostpanel" hidden></div>
      <div class="idle-slot"></div>
    </div>`;
  const $ = (s) => el.querySelector(s), board = $(".board");
  const wp = createWatchPane($(".watch-pane"), app), mp = createMatchPane($(".match-pane"), app), rp = createResultPane($(".result-pane"), app);
  const idle = createIdleSlot($(".idle-slot"), app);
  let st = null, peek = false, mySide = null, byPid = new Map();

  const bv = createBracketView($(".bv-wrap"), {
    motion: () => settings.motion,
    onPick(id) {
      const m = st?.bracket?.matches.find((x) => x.id === id);
      if (m?.state === "playing") { wp.select(id); peek = true; refresh(); }
    },
  });

  function mode() {
    if (st.phase === "finished") return "result";
    const you = st.you ?? {};
    const mine = you.role === "player" && st.bracket.matches.find((m) => m.state === "playing" && sideOf(m, you.pid));
    if (mine) return "match";
    if (you.role !== "player" || app.route.screen || peek) return st.bracket.matches.some((m) => m.state === "playing") ? "watch" : "bracket";
    return "bracket";
  }

  function update(s) {
    st = s; byPid = mapPid(s.people);
    if (!s.bracket) return;
    const you = s.you ?? {};
    bv.update({ bracket: s.bracket, people: s.people, me: you.role === "player" ? you.pid : null });
    const md = mode();
    board.dataset.mode = md;
    $(".watch-pane").hidden = md !== "watch"; $(".match-pane").hidden = md !== "match"; $(".result-pane").hidden = md !== "result";
    $(".peek-close").hidden = !(peek && you.role === "player");
    if (md === "match") {
      const m = s.bracket.matches.find((x) => x.state === "playing" && sideOf(x, you.pid));
      mySide = sideOf(m, you.pid); peek = false;
      mp.update(s, m, mySide, byPid);
    } else { mp.clear(); mySide = null; }
    if (md === "watch") wp.update(s, byPid); else if (md !== "match") wp.slot.clear();
    board.dataset.gal = md === "watch" && wp.gallery ? "1" : ""; // ギャラリー中は盤面を隠して、観戦ペインが全面を使う
    if (md === "result") rp.update(s, byPid);
    idle.update(s, idleWhere({ phase: s.phase, mode: md, role: you.role }));
    hud(); hostPanel();
  }
  const refresh = () => st && update(st);
  $(".peek-close").addEventListener("click", () => { peek = false; refresh(); });

  // ---- 上の見出し ----
  function hud() {
    const br = st.bracket, you = st.you ?? {}, left = br.matches.filter((m) => m.state !== "done");
    const round = left.length ? Math.min(...left.map((m) => m.round)) : br.rounds - 1;
    const live = br.matches.filter((m) => m.state === "playing").length;
    $(".h1").textContent = st.phase === "finished" ? "けっか" : roundName(round, br.rounds);
    let h2;
    if (st.phase === "finished") h2 = `${esc(byPid.get(st.champion)?.name ?? "?")} が優勝!`;
    else if (you.role === "player" && !app.route.screen) {
      const nm = nextMatchOf(br, you.pid);
      if (!nm) h2 = "勝ち上がりを待っています";
      else { const opp = nm[sideOf(nm, you.pid) === "a" ? "b" : "a"].pid; h2 = D.text.yourNext(opp ? esc(byPid.get(opp)?.name) : "勝ち残った人", roundName(nm.round, br.rounds)); }
    } else h2 = you.role === "out" ? "敗退しました。みんなの試合を見よう" : `いま ${live} 試合が進んでいます`;
    el.querySelector(".h2").innerHTML = h2;
    $(".h2").dataset.base = h2;
    tickHud();
  }
  function tickHud() {
    if (!st) return;
    const nx = st.round?.nextStartAt ?? 0, sec = nx ? Math.ceil((nx - app.net.now()) / 1000) : 0;
    $(".h2").innerHTML = $(".h2").dataset.base + (sec > 0 && st.phase === "running" ? ` · 次のラウンドまで ${sec} 秒` : "");
  }
  const tickT = setInterval(tickHud, 500);

  // ---- ホストの進行パネル ----
  function hostPanel() {
    const host = st.you?.isHost && !app.route.screen && st.phase === "running";
    const paused = host ? st.bracket.matches.filter((m) => m.paused && m.state === "playing") : [];
    const btn = $(".hostbtn");
    const claims = host ? st.claims ?? [] : [];
    btn.hidden = !host; btn.classList.toggle("alert", paused.length > 0 || claims.length > 0);
    const panel = $(".hostpanel");
    if (!host) return void (panel.hidden = true);
    const pn = (pid) => esc(byPid.get(pid)?.name ?? "?");
    const away_p = (m, side) => byPid.get(m[side].pid);
    const now = app.net.now();
    const why = (p) => { const d = p ? diagnose(p, now) : null; return d ? `<div class="why"><b>${esc(d.cause ?? d.label)}</b>${d.notes.map((n) => `<span>${esc(n)}</span>`).join("")}</div>` : ""; };
    const humans = (st.people ?? []).filter((p) => !p.bot && p.role !== "spectator");
    const links = humans.map((p) => { const d = diagnose(p, now); return `<div class="lk ${d.kind}"><i></i><span>${esc(p.name)}</span><em>${esc(d.label)}</em>${d.cause ? `<small>${esc(d.cause)}</small>` : ""}${d.notes.length ? `<small>${d.notes.map(esc).join(" / ")}</small>` : ""}</div>`; }).join("");
    const rule = (m, action, label) => `<button data-a="rule" data-m="${m.id}" data-act="${action}">${label}</button>`;
    const live = st.bracket.matches.filter((m) => m.state === "playing");
    panel.innerHTML = `<h3>進行(ホスト)</h3>
      ${claims.map((c) => `<div class="hp-row warn"><b>${esc(c.name)} さんが席に戻りたがっています</b><button data-a="approve" data-conn="${c.conn}">承認</button><button data-a="deny" data-conn="${c.conn}">断る</button></div>`).join("")}
      ${paused.map((m) => { const away = ["a", "b"].find((s) => byPid.get(m[s].pid)?.conn === "away") ?? "a"; return `<div class="hp-row warn"><b>${pn(m[away].pid)} さんの接続を待っています</b>${why(away_p(m, away))}${rule(m, otherSide(away), "不戦敗にする")}${rule(m, "coin", "コインで決める")}</div>`; }).join("")}
      <details${paused.length ? " open" : ""}><summary>みんなの接続(${humans.filter((p) => diagnose(p, now).kind !== "watching").length}人が要注意)</summary>${links}</details>
      <details><summary>すべての試合を裁定する(${live.length})</summary>${live.map((m) => `<div class="hp-row">${pn(m.a.pid)} vs ${pn(m.b.pid)} ${rule(m, "a", `${pn(m.a.pid)}の勝ち`)}${rule(m, "b", `${pn(m.b.pid)}の勝ち`)}${rule(m, "coin", "コイン")}</div>`).join("") || "<p>進行中の試合はありません</p>"}</details>
      <button data-a="skip">演出をスキップ</button><button data-a="close">とじる</button>`;
  }
  el.addEventListener("click", (e) => {
    const b = e.target.closest("[data-a]"); if (!b) return;
    const a = b.dataset.a;
    if (a === "host") $(".hostpanel").hidden = !$(".hostpanel").hidden;
    else if (a === "close") $(".hostpanel").hidden = true;
    else if (a === "skip") app.player.skip();
    else if (a === "approve" || a === "deny") app.net.host(a, { conn: +b.dataset.conn });
    else if (a === "rule") { app.net.host("rule", { match: b.dataset.m, action: b.dataset.act }); $(".hostpanel").hidden = true; }
  });

  return {
    bv, update, refresh,
    /** いま画面に出している試合の id(観戦ペインで選んでいる試合)。出していなければ null */
    viewing: () => (st && mode() === "watch" ? wp.selected : null),
    live(s) { byPid = mapPid(s.people); mp.live(s, byPid, mySide); wp.live(s, byPid); },
    destroy() { clearInterval(tickT); idle.destroy(); bv.destroy(); wp.destroy(); mp.destroy(); rp.destroy(); },
  };
}
