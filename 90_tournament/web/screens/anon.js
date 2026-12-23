// 名前も token も無い接続(端末を変えた・保存を消した)。名前の一覧から「これは私」(ホストが承認)か、新しく入る。
import { NAME_MAX } from "../defs.js";
import { dot, esc } from "../ui.js";

export function createAnon(el, app) {
  return {
    update(m) {
      const mine = (m.people ?? []).filter((p) => p.role !== "spectator" || !p.bot).filter((p) => !p.bot && p.pid !== app.st?.hostPid);
      el.innerHTML = `
        <div class="entry anon">
          <h1>この部屋にはもう人がいます</h1>
          <p class="tag">前に入っていた人は「これは私」を押すと、ホストが確かめてくれます。</p>
          <div class="plist">${mine.map((p) => `<div class="pl ${p.away ? "away" : ""}">${dot({ name: p.name, color: 0 })}<span class="nm">${esc(p.name)}</span><button data-pid="${p.pid}">これは私</button></div>`).join("") || "<p>まだ誰もいません</p>"}</div>
          <label class="field">はじめての人は 名前を入れて入る(試合が始まっていれば観戦になります)
            <div class="row"><input id="nm" maxlength="${NAME_MAX}" value="${esc(app.name)}"><button data-a="new">入る</button></div></label>
        </div>`;
      el.onclick = (e) => {
        const pid = e.target.dataset.pid, a = e.target.dataset.a;
        if (pid) app.net.claim(pid);
        else if (a === "new") { const n = el.querySelector("#nm").value.trim(); if (n) app.connect({ name: n }); else app.toast("名前を入れてね"); }
      };
    },
    destroy() {},
  };
}
