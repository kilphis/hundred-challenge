// 優勝・結果(9)。優勝者・順位(どのラウンドで負けたか)・対戦の記録(あいこ・手の履歴)・もう一度(ホスト)。
import { roundName } from "../defs.js";
import { gameOf } from "../games/index.js";
import { chip, esc } from "../ui.js";

export function createResultPane(el, app) {
  el.innerHTML = `<div class="rp-head"><div class="crown">👑</div><div class="champ"></div></div><div class="rp-rank"></div><details class="rp-log"><summary>対戦の記録</summary><div class="log"></div></details><button class="big again" hidden>もう一度あそぶ</button>`;
  el.querySelector(".again").addEventListener("click", () => app.net.host("again"));
  return {
    update(st, byPid) {
      const br = st.bracket, champ = byPid.get(st.champion);
      el.querySelector(".champ").innerHTML = champ ? `${chip(champ, "xl")}<b>優勝!</b>` : "";
      // 順位: 負けたラウンドごとにまとめる(決勝で負け = 準優勝)
      const lostAt = new Map();
      for (const m of br.matches) if (m.state === "done" && m.reason !== "bye" && m.winner) { const l = m[m.winner === "a" ? "b" : "a"].pid; if (l) lostAt.set(l, m.round); }
      const groups = [...new Set(lostAt.values())].sort((x, y) => y - x);
      el.querySelector(".rp-rank").innerHTML = groups.map((r) => {
        const names = [...lostAt].filter(([, rr]) => rr === r).map(([pid]) => chip(byPid.get(pid))).join("");
        return `<div class="rk"><span>${r === br.rounds - 1 ? "準優勝" : `${roundName(r, br.rounds)}で敗退`}</span>${names}</div>`;
      }).join("");
      el.querySelector(".log").innerHTML = [...br.matches].filter((m) => m.state === "done").sort((x, y) => x.round - y.round || x.index - y.index).map((m) => {
        const a = byPid.get(m.a.pid), b = byPid.get(m.b.pid), w = m.winner;
        const hist = (m.log ?? []).map((r) => `<li>${gameOf(st.settings.game).logLine(r, { a, b })}</li>`).join("");
        const how = m.reason === "bye" ? "不戦勝" : m.reason === "played" ? "" : { forfeit: "不戦敗", host: "ホスト裁定", coin: "コイン" }[m.reason] ?? "";
        return `<div class="lg"><b>${roundName(m.round, br.rounds)}</b> ${chip(a, w === "a" ? "win" : "lose")} vs ${chip(b, w === "b" ? "win" : "lose")} ${how ? `<i>${how}</i>` : ""}${hist ? `<ul>${hist}</ul>` : ""}</div>`;
      }).join("");
      el.querySelector(".again").hidden = !st.you?.isHost;
    },
    destroy() {},
  };
}
