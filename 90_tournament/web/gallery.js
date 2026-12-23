// 演出ギャラリー(cues.html)。場面を1つずつ単独で再生する。実際と同じ cues.js + cue_scenes.js を使い、state は手で用意する。
import { D, roundName } from "./defs.js";
import { createBracketView } from "./bracket_view.js";
import { createCuePlayer, createBanner } from "./cues.js";
import { scenes } from "./cue_scenes.js";
import { sfx, sfxNames, unlock } from "./sfx.js";
import { settings, apply } from "./settings.js";
import { makeBracket, finish } from "./mock_bracket.js";

apply();
const $ = (s) => document.querySelector(s);
const NAMES = ["あや", "ぽん", "ちょき", "ぐう", "ぱあ", "もち", "たま", "ふく"];
const people = NAMES.map((name, i) => ({ pid: `p${i}`, name, color: i * 2, bot: i > 0, role: "player", conn: "online" }));
const banner = createBanner($(".fxlayer"));
let bv = null, cur = null, pend = null, ME = "p0", player = null;

const stateOf = (br) => ({ phase: "running", seq: 1, people: structuredClone(people), bracket: structuredClone(br), you: { pid: ME, role: "player" } });
const apply1 = (st) => { cur = st; bv.update({ bracket: st.bracket, people: st.people, me: ME }); };
const ctx = {
  get bv() { return bv; }, showBoard() {}, banner, me: () => ME,
  flush() { if (pend) { apply1(pend); pend = null; } },
  waitState: async () => pend ?? cur, cur: () => cur, pend: () => pend,
  mine: (id) => { const m = (pend ?? cur).bracket.matches.find((x) => x.id === id); return m.a.pid === ME || m.b.pid === ME; },
};
function fresh() {
  $("#stage").replaceChildren();
  bv = createBracketView($("#stage"), { motion: () => settings.motion });
  player = createCuePlayer({ scenes, now: () => Date.now(), ctx: () => ({ get bv() { return bv; }, showBoard() {}, banner, me: ME, flush: ctx.flush, waitState: ctx.waitState, cur: ctx.cur, pend: ctx.pend, mine: ctx.mine }), onIdle: () => { ctx.flush(); bv.unmaskAll(); } });
}
const N = () => +$("#n").value;
const bracket = () => makeBracket(people.slice(0, N()).map((p) => p.pid), 7);
/** round 未満を全部終わらせ、round の試合は ready のままにした表(a 側が勝つ) */
function upTo(br, round) {
  for (const r of br.matches.map((m) => m.round).filter((v, i, a) => a.indexOf(v) === i)) {
    if (r >= round) break;
    br.matches.filter((m) => m.round === r && m.state !== "done").forEach((m) => finish(br, m.id, "a"));
  }
  return br;
}
const firstReady = (br, round) => br.matches.find((m) => m.round === round && m.state === "ready");
const withMe = (m, role) => { ME = role === "win" ? m.a.pid : role === "lose" ? m.b.pid : people.find((p) => p.pid !== m.a.pid && p.pid !== m.b.pid)?.pid ?? "p7"; };

const cases = {
  async draw() {
    const br = bracket(), order = br.order.map((s) => (s < N() ? br.seeds[s] : null));
    fresh(); cur = stateOf({ ...br, matches: [] }); pend = stateOf(br);
    bv.update({ bracket: null, people, me: ME }); // 何も出ていない状態から
    player.push({ type: "draw", seq: 1, order });
  },
  async roundStart() { const br = bracket(); fresh(); apply1(stateOf(br)); player.push({ type: "roundStart", seq: 1, round: 0, name: roundName(0, br.rounds) }); },
  async matchStart() { const br = bracket(); fresh(); const m = firstReady(br, 0); m.state = "playing"; apply1(stateOf(br)); player.push({ type: "matchStart", seq: 1, match: m.id, a: m.a.pid, b: m.b.pid }); },
  async reveal() { const br = bracket(); fresh(); const m = firstReady(br, 0); m.state = "playing"; apply1(stateOf(br)); player.push({ type: "reveal", seq: 1, match: m.id, n: 1, hands: ["rock", "paper"], result: "b" }); },
  async advance() { // 勝ち上がり(自分の勝ち)
    const br = bracket(), m = firstReady(br, 0); m.state = "playing"; withMe(m, $("#who").value); fresh(); apply1(stateOf(br));
    const pid = finish(br, m.id, "a"), loser = m.b.pid; pend = stateOf(br);
    player.push({ type: "matchEnd", seq: 2, match: m.id, winner: pid, loser, reason: "played" });
    if (m.next) player.push({ type: "advance", seq: 2, match: m.id, pid, to: m.next.match, side: m.next.side === "a" ? 0 : 1 });
  },
  async bye() { const br = bracket(); const m = br.matches.find((x) => x.reason === "bye") ?? firstReady(br, 0); fresh(); const pid = m[m.winner ?? "a"]?.pid; apply1(stateOf(br)); bv.mask(bv.keyOf(m.id)); player.push({ type: "bye", seq: 1, match: m.id, pid }); },
  async champion() {
    const br = upTo(bracket(), bracketRounds() - 1), fin = br.matches.at(-1); fin.state = "playing"; withMe(fin, $("#who").value); fresh(); apply1(stateOf(br));
    const pid = finish(br, fin.id, "a"); pend = stateOf(br); pend.phase = "finished";
    player.push({ type: "matchEnd", seq: 2, match: fin.id, winner: pid, loser: fin.b.pid, reason: "played" });
    player.push({ type: "champion", seq: 2, pid });
  },
  async away() { const br = bracket(), m = firstReady(br, 0); m.state = "playing"; fresh(); apply1(stateOf(br)); player.push({ type: "away", seq: 1, match: m.id, pid: m.a.pid }); },
};
const bracketRounds = () => Math.round(Math.log2(bracket().size));

// ---- 画面 ----
$("#n").innerHTML = [2, 3, 4, 5, 6, 7, 8].map((n) => `<option>${n}</option>`).join(""); $("#n").value = 6;
$("#btns").innerHTML = Object.keys(cases).map((k) => `<button data-c="${k}">${{ draw: "抽選", roundStart: "ラウンド開始", matchStart: "試合開始", reveal: "手の公開", advance: "勝ち上がり", bye: "不戦勝", champion: "優勝", away: "切断" }[k]}</button>`).join("");
$("#btns").addEventListener("click", (e) => { const c = e.target.dataset.c; if (c) { unlock(); cases[c](); } });
$("#sfx").innerHTML = sfxNames.map((n) => `<button data-n="${n}">${n}</button>`).join("");
$("#sfx").addEventListener("click", (e) => { if (e.target.dataset.n) { unlock(); sfx.play(e.target.dataset.n); } });
$("#motion").checked = settings.motion; $("#motion").onchange = (e) => settings.set("motion", e.target.checked);
$("#sound").checked = settings.sound; $("#sound").onchange = (e) => settings.set("sound", e.target.checked);

// ?tune: 長さ・色のつまみ(D を直接書き換える。次に再生する場面から効く)
if (new URLSearchParams(location.search).has("tune")) {
  const rows = [
    ["札が落ちる 間隔(ms)", D.cue.fall, "staggerMs", 30, 400, 10], ["札が落ちる 長さ(ms)", D.cue.fall, "durMs", 200, 1500, 20],
    ["飛ぶ 長さ(ms)", D.cue.fly, "durMs", 300, 2000, 20], ["飛ぶ 弧の高さ", D.cue.fly, "arc", 0, 140, 2],
    ["揺れる 長さ(ms)", D.cue.shake, "durMs", 200, 1600, 20], ["紙吹雪の数(優勝)", D.cue.confetti, "n", 0, 140, 2], ["紙吹雪の数(勝ち上がり)", D.cue.confetti, "win", 0, 80, 2],
    ["カメラの動き(ms)", D.camera, "easeMs", 0, 1500, 20], ["勝敗の間(ms)", D.cue.hold, "matchEnd", 200, 4000, 50], ["勝ち上がりの間(ms)", D.cue.hold, "advance", 200, 4000, 50],
  ];
  const base = D.palette.slice();
  const html = rows.map(([l, o, k, a, b, s], i) => `<label>${l} <input type="range" data-i="${i}" min="${a}" max="${b}" step="${s}" value="${o[k]}"><output>${o[k]}</output></label>`).join("") +
    `<label>色相 <input type="range" id="hue" min="0" max="360" value="0"><output>0</output></label><label>背景 <input type="color" id="bg" value="#fff6e8"></label>`;
  const box = document.createElement("div"); box.className = "tune"; box.innerHTML = html; $("#side").appendChild(box);
  box.addEventListener("input", (e) => {
    const i = e.target.dataset.i;
    if (i != null) { const [, o, k] = rows[i]; o[k] = +e.target.value; e.target.nextElementSibling.textContent = e.target.value; }
    if (e.target.id === "hue") {
      const h = +e.target.value; e.target.nextElementSibling.textContent = h;
      D.palette.splice(0, D.palette.length, ...base.map((c) => rotate(c, h)));
    }
    if (e.target.id === "bg") document.documentElement.style.setProperty("--bg", e.target.value);
  });
}
function rotate(hex, deg) {
  const n = parseInt(hex.slice(1), 16), r = n >> 16, g = (n >> 8) & 255, b = n & 255;
  const a = (deg * Math.PI) / 180, c = Math.cos(a), s = Math.sin(a);
  const m = [[.213 + c * .787 - s * .213, .715 - c * .715 - s * .715, .072 - c * .072 + s * .928], [.213 - c * .213 + s * .143, .715 + c * .285 + s * .140, .072 - c * .072 - s * .283], [.213 - c * .213 - s * .787, .715 - c * .715 + s * .715, .072 + c * .928 + s * .072]];
  const f = (row) => Math.max(0, Math.min(255, Math.round(row[0] * r + row[1] * g + row[2] * b)));
  return `#${[f(m[0]), f(m[1]), f(m[2])].map((v) => v.toString(16).padStart(2, "0")).join("")}`;
}
fresh(); apply1(stateOf(bracket()));
