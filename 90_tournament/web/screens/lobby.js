// ロビー(2・3)。ホストにはコード・招待 URL・設定・ボット・「組み合わせを決める」。参加者は一覧と待ち表示。
import { diagnose } from "../diag.js";
import { D } from "../defs.js";
import { store } from "../net.js";
import { sfx } from "../sfx.js";
import { games, gameOf } from "../games/index.js";
import { esc, dot, copyText } from "../ui.js";
import { createIdleSlot, idleWhere } from "./idle_slot.js";

export function createLobby(el, app) {
  const seen = new Set();
  let first = true, st = null;
  const baseKey = "kachi.base";
  el.innerHTML = `
    <div class="lobby">
      <section class="invite" hidden>
        <div class="codebig"></div>
        <label class="field">招待 URL(友だちに送る)
          <div class="row"><input class="url" readonly><button data-a="copy">コピー</button></div>
        </label>
        <label class="field small">公開 URL の元(自動で入らないとき、cloudflared などの https://… を貼る)
          <input class="base" placeholder="https://example.trycloudflare.com">
        </label>
        <p class="small">ホストに戻る用の URL(ブックマークしておく): <button data-a="secret">コピー</button></p>
      </section>
      <section class="who"><h2>${D.text.roles.playersTitle} <span class="n"></span></h2><div class="plist"></div></section>
      <section class="spec"><h2>${D.text.roles.spectatorsTitle} <span class="sn"></span></h2><div class="slist"></div></section>
      <button class="rolebtn" data-a="role" hidden></button>
      <section class="wait" hidden><p>${D.text.wait}<span class="dots"></span></p></section>
      <section class="settings"><div class="row games" hidden>${Object.entries(games).map(([id, g]) => `<button data-a="game" data-g="${id}">${g.name}</button>`).join("")}</div><span class="rule"></span>
        <div class="row opts" hidden></div>
        <div class="row bots" hidden><button data-a="bot" data-n="1">ボットを足す</button><button data-a="bot" data-n="3">+3</button></div>
      </section>
      <section class="claims" hidden></section>
      <button class="big go" data-a="draw" hidden>組み合わせを決める</button>
      <div class="idle-lobby"></div>
    </div>`;
  const $ = (s) => el.querySelector(s);
  const idleSlot = createIdleSlot($(".idle-lobby"), app); // ひま時間の学習カード(ゲームに idle があるときだけ)
  const info = app.info ?? {};
  const baseUrl = () => ($(".base").value.trim() || info.publicUrl || info.lanUrl || location.origin).replace(/\/$/, "");
  const inviteUrl = () => `${baseUrl()}/?code=${st?.code}`;

  el.addEventListener("click", async (e) => {
    const b = e.target.closest("[data-a]"); if (!b) return;
    const a = b.dataset.a;
    if (a === "copy") app.toast((await copyText(inviteUrl())) ? "招待 URL をコピーしました" : "コピーできませんでした");
    else if (a === "bot") for (let i = 0; i < +b.dataset.n; i++) app.net.host("addbot");
    else if (a === "secret") app.toast((await copyText(`${location.origin}/?k=${app.net.token}#${st.code}`)) ? "ホスト用の URL をコピーしました" : "コピーできませんでした");
    else if (a === "approve" || a === "deny") app.net.host(a, { conn: +b.dataset.conn });
    else if (a === "game") app.net.host("setgame", { action: b.dataset.g });
    else if (a === "opt") app.net.host("setopt", { key: b.dataset.k, action: b.dataset.v });
    else if (a === "draw") app.net.host("draw");
    else if (a === "role") app.net.setRole(b.dataset.to);
    else if (a === "kick") app.net.host("kick", { pid: b.dataset.pid });
  });
  $(".base").value = store.get(baseKey) || "";
  $(".base").addEventListener("input", () => { store.set(baseKey, $(".base").value.trim()); $(".url").value = inviteUrl(); });

  function update(s) {
    st = s;
    idleSlot.update(s, idleWhere({ phase: s.phase, role: s.you?.role }));
    const host = s.you?.isHost, players = s.people.filter((p) => p.role !== "spectator");
    $(".invite").hidden = !host; $(".bots").hidden = !host; $(".wait").hidden = !!host; $(".go").hidden = !host;
    const opts = s.settings.options ?? [], chosen = (o) => o.choices.find((c) => c.id === o.value)?.label ?? o.value;
    $(".rule").textContent = gameOf(s.settings.game).ruleText(s.settings) + opts.map((o) => ` · ${D.optNames[o.key] ?? o.key}: ${chosen(o)}`).join("");
    $(".opts").hidden = !host || !opts.length;
    $(".opts").innerHTML = opts.map((o) => `<span class="small">${esc(D.optNames[o.key] ?? o.key)}</span>${o.choices.map((c) => `<button data-a="opt" data-k="${esc(o.key)}" data-v="${esc(c.id)}" class="${c.id === o.value ? "on" : ""}">${esc(c.label)}</button>`).join("")}`).join("");
    $(".games").hidden = !host;
    el.querySelectorAll("[data-a=game]").forEach((b) => b.classList.toggle("on", b.dataset.g === s.settings.game));
    const cl = $(".claims"); cl.hidden = !(host && s.claims?.length);
    cl.innerHTML = (s.claims ?? []).map((c) => `<div class="pl"><span class="nm">${esc(c.name)} さんが戻りたがっています</span><button data-a="approve" data-conn="${c.conn}">承認</button><button data-a="deny" data-conn="${c.conn}">断る</button></div>`).join("");
    $(".codebig").textContent = s.code; $(".url").value = inviteUrl();
    $(".n").textContent = `(${players.length}人)`;
    const dg = new Map(host ? s.people.map((p) => [p.pid, diagnose(p, app.net.now())]) : []);
    // 画面が裏の人・切断中の人は、抽選では席に座らない(サーバーも同じ判定)
    const idle = players.filter((p) => dg.get(p.pid) && ["hidden", "away"].includes(dg.get(p.pid).kind)).length;
    const seat = host ? players.length - idle : players.length;
    const row = (p) => `
      <div class="pl ${seen.has(p.pid) ? "" : "pop-in"} ${p.conn === "away" ? "away" : ""} ${dg.get(p.pid)?.kind === "hidden" ? "hid" : ""} ${p.pid === s.you?.pid ? "me" : ""}" ${dg.get(p.pid)?.cause ? `title="${esc(dg.get(p.pid).cause)}"` : ""}>
        ${dot(p)}<span class="nm">${esc(p.name)}</span>${p.bot ? '<i class="bot">BOT</i>' : ""}${p.pid === s.hostPid ? '<i class="host">ホスト</i>' : ""}${dg.has(p.pid) && !p.bot && !["watching", "unknown"].includes(dg.get(p.pid).kind) ? `<i class="lkst ${dg.get(p.pid).kind}">${esc(dg.get(p.pid).label)}${p.role === "player" ? ` · ${D.diag.out}` : ""}</i>` : ""}
        ${host && p.pid !== s.you.pid ? `<button class="x" data-a="kick" data-pid="${p.pid}" aria-label="外す">×</button>` : ""}
      </div>`;
    $(".plist").innerHTML = players.map(row).join("");
    const specs = s.people.filter((p) => p.role === "spectator");
    $(".sn").textContent = `(${specs.length}人)`;
    $(".slist").innerHTML = specs.map(row).join("") || `<span class="small">${D.text.roles.noSpectators}</span>`;
    // 自分の役の切り替え(ロビーだけ。参加者が上限なら観戦者→参加者は押せない)
    const me = s.you, rb = $(".rolebtn"), R = D.text.roles, full = players.filter((p) => p.role === "player").length >= s.settings.maxPlayers;
    rb.hidden = !me || s.phase !== "lobby";
    if (me) {
      const toSpec = me.role !== "spectator";
      rb.dataset.to = toSpec ? "spectator" : "player";
      rb.textContent = toSpec ? R.toSpectator : full ? R.full(s.settings.maxPlayers) : R.toPlayer;
      rb.disabled = !toSpec && full;
    }
    if (!first && s.people.some((p) => !seen.has(p.pid))) sfx.play("join");
    s.people.forEach((p) => seen.add(p.pid)); first = false;
    const g = $(".go"); g.disabled = seat < 2; g.textContent = seat < 2 ? (idle ? `席に着ける人が足りません(裏・切断 ${idle}人)` : "2人以上で始められます") : `組み合わせを決める(${seat}人${idle ? ` · 裏・切断 ${idle}人は外れます` : ""})`;
  }
  return { update, destroy() { idleSlot.destroy(); } };
}
