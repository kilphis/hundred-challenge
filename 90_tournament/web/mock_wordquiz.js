// 偽サーバーの単語クイズ。mock_net.js から呼ばれ、試合 m の m.g を持つ。view の形は PROTOCOL.md の match.game(wordquiz)と同じ。
// 帳は自作の12語を JS に埋めてある(授業資料の語は web/ に置かない)。ボットは D.wordquiz.mock の時間・正答率で押す。
import { D } from "./defs.js";

const T = D.wordquiz, M = T.mock;
const rnd = (a, b) => a + Math.random() * (b - a);
const shuffle = (xs) => xs.map((x) => [Math.random(), x]).sort((p, q) => p[0] - q[0]).map((p) => p[1]);
const FORMS = ["en2ja", "ja2en", "def2en"];
const W = (word, pos, ipa, ja, def) => ({ word, pos, ipa, ja, def });
export const WORDS = [
  W("library", "n.", "ˈlaɪbrəri", "図書館", "a building with many books that people can read"), W("bridge", "n.", "brɪdʒ", "橋", "a structure that lets you cross a river"),
  W("teacher", "n.", "ˈtiːtʃər", "先生", "a person whose job is to help students learn"), W("garden", "n.", "ˈɡɑːrdn", "庭", "a piece of land where flowers or vegetables grow"),
  W("window", "n.", "ˈwɪndoʊ", "窓", "an opening in a wall that lets in light"), W("season", "n.", "ˈsiːzn", "季節", "one of the four parts of the year"),
  W("borrow", "v.", "ˈbɑːroʊ", "借りる", "to take something and give it back later"), W("arrive", "v.", "əˈraɪv", "到着する", "to reach the place you were going to"),
  W("forget", "v.", "fərˈɡet", "忘れる", "to fail to remember something"), W("carry", "v.", "ˈkæri", "運ぶ", "to hold something and take it to another place"),
  W("quiet", "adj.", "ˈkwaɪət", "静かな", "making very little noise"), W("heavy", "adj.", "ˈhevi", "重い", "weighing a lot and hard to lift"),
];

/** env = { cfg, OFFSET, at(ms, fn), push(...cues), person(pid), endMatch(m, winner, reason) } */
export function createMockWordquiz(env) {
  const { cfg, OFFSET, at, push, person, endMatch, opt } = env;

  /** 1問を作る。同じ品詞を優先して誤答3つ(自作の帳なので除外規則は省く) */
  function makeQ(g) {
    const w = WORDS[g.bag[g.n % g.bag.length]], pool = FORMS.includes(opt("form")) ? [opt("form")] : FORMS, form = pool[g.n % pool.length]; // 出題形式の設定(混ぜる=3形式を順に)
    const others = shuffle(WORDS.filter((x) => x !== w)).sort((x, y) => (y.pos === w.pos) - (x.pos === w.pos)).slice(0, 3);
    const xs = shuffle([w, ...others]), label = (x) => (form === "en2ja" ? x.ja : x.word);
    g.q = { w, form, choices: xs.map(label), answer: xs.indexOf(w),
      prompt: form === "en2ja" ? w.word : form === "ja2en" ? w.ja : w.def.replaceAll(w.word, "＿＿"), hint: form === "en2ja" ? `(${w.pos}) ${w.ipa}` : `(${w.pos})` };
  }
  const moveOf = (g) => (g.q.form === "def2en" ? M.moveDefMs : M.moveMs); // 定義→英だけ長い(サーバーと同じ)
  function newRound(m) {
    const g = m.g;
    const startAt = Date.now() + OFFSET + M.introMs; // 出題形式の帯が消えて回答が開く時刻(サーバー時刻)。制限時間はここから
    g.n += 1; makeQ(g);
    Object.assign(g, { status: "playing", result: null, ms: null, foul: { a: false, b: false }, mine: { a: null, b: null }, paused: false, startAt, deadline: startAt + moveOf(g) });
    arm(m);
  }
  const start = (m) => { m.g = { n: 0, wins: { a: 0, b: 0 }, voids: 0, bag: shuffle(WORDS.map((_, i) => i)) }; newRound(m); };

  /** 時間切れの予約と、ボット(と ?auto=1 のあなた)の押す予約。pause からの再開でも呼ぶ */
  function arm(m) {
    const g = m.g, n = g.n, live = (s) => g.n === n && g.status === "playing" && !g.paused && g.mine[s] == null;
    clearTimeout(g.dt);
    g.dt = at(g.paused ? 1e9 : (g.deadline - Date.now() - OFFSET) * cfg.speed, () => { if (g.n === n && g.status === "playing" && !g.paused) voidQ(m); });
    for (const s of ["a", "b"]) {
      const who = person(m[s].pid), auto = who && !who.bot && cfg.auto;
      if (!who?.bot && !auto) continue;
      at(M.introMs * cfg.speed + (g.q.form === "def2en" ? rnd(M.botDefMinMs, M.botDefMaxMs) : rnd(M.botMinMs, M.botMaxMs)) * (auto ? 0.4 : 1), () => {
        if (!live(s)) return;
        const wrong = [0, 1, 2, 3].filter((i) => i !== g.q.answer);
        input(m, s, { op: "pick", n: g.n, i: Math.random() * 100 < M.botAccPct ? g.q.answer : wrong[Math.floor(Math.random() * 3)] });
      });
    }
  }

  function input(m, s, data) {
    const g = m.g;
    if (!g || !s || data.op !== "pick" || data.n !== g.n || g.status !== "playing" || g.paused || g.foul[s] || !(data.i >= 0 && data.i < 4) || Date.now() + OFFSET < g.startAt) return;
    g.mine[s] = data.i;
    if (data.i === g.q.answer) return resolve(m, s);
    g.foul[s] = true;
    if (g.foul.a && g.foul.b) voidQ(m); else push();
  }

  function close(m, result, after) {
    const g = m.g;
    g.status = "revealing"; g.result = result; clearTimeout(g.dt);
    (m.log ||= []).push({ n: g.n, form: g.q.form, word: g.q.w.word, pos: g.q.w.pos, ja: g.q.w.ja, result, ms: g.ms, foul: [g.foul.a, g.foul.b] });
    push(["reveal", { match: m.id, n: g.n, game: "wordquiz", result, answer: g.q.answer, word: g.q.w.word }]);
    at(M.revealHold, after);
  }
  function resolve(m, s) {
    const g = m.g;
    g.wins[s]++; g.voids = 0; g.ms = Date.now() + OFFSET - g.startAt;
    close(m, s, () => { if (g.wins[s] >= M.need) endMatch(m, s, "played"); else { newRound(m); push(); } });
  }
  function voidQ(m) {
    const g = m.g;
    g.voids++;
    close(m, "timeout", () => { if (g.voids >= M.voidCap) endMatch(m, Math.random() < 0.5 ? "a" : "b", "coin"); else { newRound(m); push(); } });
  }

  function view(m, side) {
    const g = m.g, rev = g.status === "revealing", q = g.q;
    const done = rev && (g.result === "timeout" ? g.voids >= M.voidCap : g.wins[g.result] >= M.need);
    const w = q.w;
    return { game: "wordquiz", n: g.n, status: rev ? (done ? "done" : "revealing") : "playing", side, form: q.form, prompt: q.prompt, hint: q.hint, choices: q.choices,
      mine: side ? g.mine[side] : null, foul: [g.foul.a, g.foul.b], answer: rev ? q.answer : null, word: rev ? { word: w.word, pos: w.pos, ipa: w.ipa, ja: w.ja, def: w.def } : null,
      result: rev ? g.result : null, ms: rev && g.result !== "timeout" ? g.ms : null, wins: [g.wins.a, g.wins.b], need: M.need, voids: g.voids,
      startAt: g.startAt, totalMs: moveOf(g), deadlineAt: g.paused ? 0 : g.deadline, remainMs: g.paused ? g.remain : 0, paused: g.paused };
  }
  /** study の返事。練習帳から n 枚(本物は帳の語から。単語クイズ以外は呼ばれず [] を返す) */
  const study = (n = D.wordquiz.mock.studyCards) => shuffle(WORDS).slice(0, n).map((w) => ({ word: w.word, pos: w.pos, ja: w.ja, def: w.def }));
  return { start, arm, input, view, study };
}
