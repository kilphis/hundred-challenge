// 画面側の対戦ゲームの登録簿(差し替え口)。サーバーの settings.game と同じ id。
// GameView = { mount(el, ctx), update(view, extra), unmount() }。normalize は view から n・勝者側などを読む入口。
// ruleText(settings) = ロビーの規則の行。logLine(r, {a, b}) = 結果画面の「対戦の記録」の1行(HTML。名前は esc 済み)。
import { D } from "../defs.js";
import { esc } from "../ui.js";
import { createRps, normalize } from "./rps.js";
import { createMake10, normalize as normalizeMake10 } from "./make10.js";
import { createWordquiz, normalize as normalizeWordquiz } from "./wordquiz.js";
import { idle as idleWordquiz } from "./wordquiz_study.js";

const HAND = D.rps.hands;

export const games = {
  rps: {
    name: "じゃんけん", create: createRps, normalize,
    ruleText: (s) => `じゃんけん · ${s.need}本先取 · 制限 ${s.moveSec} 秒`,
    logLine: (r, { a, b }) => `${r.n}回目 ${HAND[r.hands[0]]} - ${HAND[r.hands[1]]} ${r.result === "draw" ? "あいこ" : r.result === "a" ? `${esc(a?.name)}の勝ち` : `${esc(b?.name)}の勝ち`}${r.auto?.some(Boolean) ? "(おまかせ)" : ""}`,
  },
  make10: {
    name: "メイクテン", create: createMake10, normalize: normalizeMake10,
    ruleText: (s) => `メイクテン · 4つの数で10 · HP ${s.need}(${s.need}回当てた方の勝ち) · 制限 ${s.moveSec} 秒`,
    logLine: (r, { a, b }) => `${r.n}問目 ${(Array.isArray(r.nums[0]) ? r.nums : [r.nums]).map((q) => q.join(" ")).join(" / ")} ${r.result === "timeout" ? `時間切れ(答えの一例 <code>${esc(r.expr)}</code>)` : `${esc((r.result === "a" ? a : b)?.name)}の勝ち <code>${esc(r.expr)}</code>`}`,
  },
  wordquiz: {
    name: "単語クイズ", create: createWordquiz, normalize: normalizeWordquiz, idle: idleWordquiz,
    ruleText: (s) => `単語クイズ · 早押し ${s.need}点先取 · 制限 ${s.moveSec} 秒(定義は ${D.wordquiz.defMoveSec} 秒)`,
    logLine: (r, { a, b }) => `${r.n}問目 ${esc(r.word)} ${esc(r.ja)} ${r.result === "timeout" ? "点なし" : `${esc((r.result === "a" ? a : b)?.name)}が先に正解${r.ms != null ? ` ${(r.ms / 1000).toFixed(1)}秒` : ""}`}`,
  },
};
export const gameOf = (id) => games[id] ?? games.rps;
