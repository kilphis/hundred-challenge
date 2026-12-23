// 偽サーバーのメイクテン。mock_net.js から呼ばれ、試合 m の m.g を持つ。view の形は PROTOCOL.md の match.game(make10)と同じ。
// 2人は別々の問題(nums/answer/merges は側ごと)。tier はこの偽サーバーでは飾り(本物は解の数で段階を揃える)。HP = need - 相手の勝ち数。
// 問題は make10_logic.js の newProblem。ボットは solve の答えを D.make10.mock の時間で、3段階(合体の丸が 1→2→3 と点く)で送る。
import { D } from "./defs.js";
import { newProblem, replay, isTen, expr, show } from "./games/make10_logic.js";

const T = D.make10, M = T.mock;
const rnd = (a, b) => a + Math.random() * (b - a);

/** env = { cfg, OFFSET, at(ms, fn), push(...cues), person(pid), endMatch(m, winner, reason) } */
export function createMock10(env) {
  const { cfg, OFFSET, at, push, person, endMatch } = env;

  function newRound(m) {
    const g = m.g, pa = newProblem(), pb = newProblem();
    Object.assign(g, { n: g.n + 1, tier: Math.floor(Math.random() * 3), nums: { a: pa.nums, b: pb.nums }, answer: { a: pa.answer, b: pb.answer },
      merges: { a: [], b: [] }, passed: { a: false, b: false },
      status: "playing", result: null, expr: null, exprT: null, paused: false, deadline: Date.now() + OFFSET + T.moveMs });
    arm(m);
  }
  const start = (m) => { m.g = { n: 0, wins: { a: 0, b: 0 }, timeouts: 0 }; newRound(m); };

  /** 時間切れの予約と、ボット(と ?auto=1 のあなた)の手の予約。pause からの再開でも呼ぶ */
  function arm(m) {
    const g = m.g, n = g.n, live = () => g.n === n && g.status === "playing" && !g.paused;
    clearTimeout(g.dt);
    g.dt = at(g.paused ? 1e9 : (g.deadline - Date.now() - OFFSET) * cfg.speed, () => { if (live()) timeout(m); });
    for (const s of ["a", "b"]) {
      const who = person(m[s].pid), auto = who && !who.bot && cfg.auto;
      if (!who?.bot && !auto) continue;
      const total = rnd(M.botMinMs, M.botMaxMs) * (auto ? 0.4 : 1);
      for (let k = 1; k <= 3; k++) at((total * k) / 3, () => { if (live() && !g.passed[s]) botStep(m, s); });
    }
  }
  /** 答えの先頭から「いまの合体数 + 1」個を送る(人と同じ受け口) */
  function botStep(m, s) {
    const g = m.g;
    input(m, s, { op: "steps", n: g.n, steps: g.answer[s].slice(0, g.merges[s].length + 1) });
  }

  function input(m, s, data) {
    const g = m.g;
    if (!g || !s || data.n !== g.n || g.status !== "playing" || g.paused || g.passed[s]) return;
    if (data.op === "pass") {
      g.passed[s] = true;
      if (g.passed.a && g.passed.b) timeout(m); else push();
    } else if (data.op === "steps" && Array.isArray(data.steps)) {
      const xs = replay(g.nums[s], data.steps);
      if (!xs) return;
      g.merges[s] = data.steps.map(({ a, o, b }) => ({ a, o, b }));
      if (data.steps.length === T.count - 1 && isTen(xs)) resolve(m, s); else push();
    }
  }

  const hp = (g) => [T.need - g.wins.b, T.need - g.wins.a];
  function close(m, result, text, after) {
    const g = m.g;
    g.status = "revealing"; g.result = result; g.expr = text; clearTimeout(g.dt);
    (m.log ||= []).push({ n: g.n, tier: g.tier, nums: [g.nums.a, g.nums.b], result, expr: text });
    push(["reveal", { match: m.id, n: g.n, game: "make10", result, expr: text, hp: hp(g), tier: g.tier }]);
    at(M.revealHold, after);
  }
  function resolve(m, s) {
    const g = m.g;
    g.wins[s]++; g.timeouts = 0;
    close(m, s, expr(g.nums[s], g.merges[s]), () => { if (g.wins[s] >= T.need) endMatch(m, s, "played"); else { newRound(m); push(); } });
  }
  function timeout(m) {
    const g = m.g;
    g.timeouts++;
    g.exprT = { a: expr(g.nums.a, g.answer.a), b: expr(g.nums.b, g.answer.b) }; // 時間切れの答えの例は「自分の問題」の分
    close(m, "timeout", g.exprT.a, () => { if (g.timeouts >= M.timeoutCap) endMatch(m, Math.random() < 0.5 ? "a" : "b", "coin"); else { newRound(m); push(); } });
  }

  function view(m, side) {
    const g = m.g, rev = g.status === "revealing";
    const done = rev && (g.result === "timeout" ? g.timeouts >= M.timeoutCap : g.wins[g.result] >= T.need);
    const orb = (s) => (replay(g.nums[s], g.merges[s]) ?? []).map(show); // いまの玉(合体後の札)。式は載せない
    const exprV = !rev ? null : g.result === "timeout" ? g.exprT[side ?? "a"] : g.expr;
    return { game: "make10", n: g.n, status: rev ? (done ? "done" : "revealing") : "playing", side, tier: g.tier, nums: g.nums[side ?? "a"],
      orbs: [orb("a"), orb("b")], hp: hp(g), mine: side ? g.merges[side] : null, progress: [g.merges.a.length, g.merges.b.length], passed: [g.passed.a, g.passed.b],
      result: rev ? g.result : null, expr: exprV, wins: [g.wins.a, g.wins.b], need: T.need, timeouts: g.timeouts,
      totalMs: T.moveMs, deadlineAt: g.paused ? 0 : g.deadline, remainMs: g.paused ? g.remain : 0, paused: g.paused };
  }
  return { start, arm, input, view, botStep };
}
