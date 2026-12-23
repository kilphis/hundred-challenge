// 入口(1)。名前を入れて「部屋を作る」か「コードで入る」。招待 URL(?code=)からは名前だけ。
import { D, NAME_MAX } from "../defs.js";
import { store } from "../net.js";
import { esc } from "../ui.js";

export function createEntry(el, app) {
  const code = app.route.code, last = store.get("kachi.last");
  el.innerHTML = `
    <div class="entry">
      <h1>${D.text.appName}</h1>
      <p class="tag">${D.text.tagline}</p>
      <label class="field">あなたの名前<input id="name" maxlength="${NAME_MAX}" value="${esc(app.name)}" placeholder="${NAME_MAX}文字まで" autocomplete="off"></label>
      <div class="rolepick" role="radiogroup" aria-label="${D.text.roles.pick}">
        <label><input type="radio" name="role" value="player" checked><span>${D.text.roles.player}</span></label>
        <label><input type="radio" name="role" value="spectator"><span>${D.text.roles.spectator}</span></label>
      </div>
      ${code ? `
        <button class="big" data-a="join">${esc(code)} に入る</button>
      ` : `
        ${app.info?.isHost ? `<button class="big" data-a="create">部屋を作る</button><div class="or">または コードで入る</div>` : ""}
        <div class="row"><input id="code" maxlength="6" placeholder="K7QD" autocapitalize="characters" autocomplete="off"><button data-a="join">入る</button></div>
        ${last ? `<button class="ghost" data-a="back">前の部屋(${esc(last)})にもどる</button>` : ""}
      `}
      <p class="note" hidden></p>
    </div>`;
  const $ = (s) => el.querySelector(s);
  let busy = false;
  const role = () => el.querySelector("input[name=role]:checked")?.value ?? "player";
  const go = (patch) => {
    const name = $("#name").value.trim();
    if (!name) { app.toast("名前を入れてね"); $("#name").focus(); return; }
    if (busy) return;
    busy = true;
    el.querySelectorAll("button").forEach((b) => (b.disabled = true));
    $(".note").hidden = false; $(".note").textContent = "つないでいます…";
    if (patch.create) app.createRoom(name, role()).catch((err) => { app.toast(err.message); busy = false; el.querySelectorAll("button").forEach((b) => (b.disabled = false)); $(".note").hidden = true; });
    else app.connect({ name, role: role(), ...patch });
    setTimeout(() => { busy = false; el.querySelectorAll("button").forEach((b) => (b.disabled = false)); $(".note").hidden = true; }, 6000);
  };
  el.addEventListener("click", (e) => {
    const a = e.target.dataset.a;
    if (a === "create") go({ create: true });
    else if (a === "join") {
      const c = (code ?? $("#code").value).trim().toUpperCase();
      if (!c) return app.toast("コードを入れてね");
      go({ code: c });
      history.replaceState(null, "", `?code=${c}`);
    } else if (a === "back") { go({ code: last }); history.replaceState(null, "", `?code=${last}`); }
  });
  el.addEventListener("keydown", (e) => { if (e.key === "Enter") el.querySelector(".big").click(); });
  return { update() {}, destroy() {} };
}
