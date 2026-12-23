// 偽サーバー。net.js と同じ口で、ボット数人 + あなたで 抽選 → 優勝 まで自動で進む。
// URL の ?n=人数(2〜16) ?speed=倍速 ?auto=1(あなたの手も自動) ?spec=観戦者数 ?seed= ?game=rps|make10|wordquiz で変えられる(ロビーでホストが選んでもよい)。
// 流す state / cue の形は PROTOCOL.md と同じ(cue を先に、そのあと state)。
import { makeBracket, finish } from "./mock_bracket.js";
import { D, roundName } from "./defs.js";
import { createMock10 } from "./mock_make10.js";
import { createMockWordquiz } from "./mock_wordquiz.js";
import { store } from "./net.js";

const NAMES = ["ぽん", "ちょき", "ぐう", "ぱあ", "もち", "たま", "ふく", "こま", "まる", "ひよ", "ねこ", "きつね", "たぬき", "うさぎ", "くま"];
const HANDS = ["rock", "scissors", "paper"];
const BEATS = { rock: "scissors", scissors: "paper", paper: "rock" };
const OFFSET = 2000; // サーバー時計はこちらより 2 秒進んでいる(補正の確認用)
const MOVE_MS = 12000, REVEAL_HOLD = 2600, DRAW_HOLD = 4200, ROUND_HOLD = 3800, DRAW_CAP = 8;
const rnd = (a, b) => a + Math.random() * (b - a);
const pick = () => HANDS[Math.floor(Math.random() * 3)];
const other = (s) => (s === "a" ? "b" : "a");

export function createNet(o = {}) {
  const q = new URLSearchParams(location.search);
  const cfg = {
    n: Math.min(16, Math.max(2, +(q.get("n") || o.n || 8))), speed: +(q.get("speed") || 1),
    auto: q.get("auto") === "1", spec: +(q.get("spec") || 0), lspec: +(q.get("lspec") || 0), // lspec = ロビーにいる観戦者の数(見た目の確認用)
    seed: +(q.get("seed") || Date.now()), game: ["make10", "wordquiz"].includes(q.get("game")) ? q.get("game") : "rps",
  };
  const handlers = {};
  const net = { status: "idle", offset: OFFSET, pid: "p0", token: "mock", code: "MOCK", isHost: true, role: "player", lastSeq: 0, cfg,
    on(t, f) { (handlers[t] ||= []).push(f); return net; }, now: () => Date.now() + OFFSET, mock: {} };
  const wire = (m) => JSON.parse(JSON.stringify(m)); // 本物と同じく、値渡しにする
  const emit = (t, m) => setTimeout(() => (handlers[t] || []).forEach((f) => f(wire(m))), 0);
  const T = (ms) => ms / cfg.speed;
  let timers = [], seq = 0, room, wishRole = q.get("role"), myName = store.get("kachi.name") || "あなた";
  const at = (ms, fn) => { const t = setTimeout(fn, T(ms)); timers.push(t); return t; };

  const reset = () => {
    timers.forEach(clearTimeout); timers = []; seq = 0;
    room = { code: "MOCK", phase: "lobby", hostPid: "p0", settings: settingsOf(cfg.game),
      people: [{ pid: "p0", name: myName, color: 0, bot: false, role: "player", away: false }], bracket: null, round: -1, champion: null, nextStartAt: 0 };
  };
  // ゲームごとの [先取点, 制限秒]。新しいゲームはここと mocks に1行ずつ足す
  const RULES = { rps: [1, 12], make10: [D.make10.need, D.make10.moveMs / 1000], wordquiz: [D.wordquiz.mock.need, D.wordquiz.mock.moveMs / 1000] };
  const optVals = {}; // ロビーで選んだ設定(key → 値)。「もう一度」でも残る
  const settingsOf = (game) => ({ game, maxPlayers: 16, need: RULES[game][0], moveSec: RULES[game][1], awayWaitSec: 60,
    options: (game === "wordquiz" ? [{ key: "deck", value: "sample", choices: [{ id: "sample", label: D.wordquiz.mock.deckLabel }] },
      { key: "form", value: "mix", choices: D.wordquiz.mock.formChoices }] : []).map((o) => ({ ...o, value: optVals[o.key] ?? o.value })) });
  const mockOf = () => mocks[room.settings.game]; // rps は本体(このファイル)が持つので undefined
  const meOf = (m) => (m.a.pid === "p0" ? "a" : m.b.pid === "p0" ? "b" : null);
  const person = (pid) => room.people.find((p) => p.pid === pid);

  function gameView(m, side) {
    const mo = mockOf();
    if (mo) return mo.view(m, side);
    const g = m.g;
    const rev = g.status === "revealing";
    return { game: "rps", n: g.n, status: rev ? (g.result !== "draw" ? "done" : "revealing") : g.status, side,
      mine: side ? g.sel[side] : null, locked: side ? g.locked[side] : g.locked.a, oppLocked: side ? g.locked[other(side)] : g.locked.b,
      hands: rev ? [g.sel.a, g.sel.b] : null, result: rev ? g.result : null, auto: [false, false], wins: [0, 0], need: 1, drawCount: g.drawCount,
      deadlineAt: g.paused ? 0 : g.deadline, remainMs: g.paused ? g.remain : 0, paused: g.paused };
  }
  function stateMsg() {
    const br = room.bracket;
    const bracket = br && { size: br.size, rounds: br.rounds, names: Array.from({ length: br.rounds }, (_, i) => roundName(i, br.rounds)), matches: br.matches.map(({ g, ...m }) => ({
      ...m, reason: m.reason ?? "", winner: m.winner === "a" ? 0 : m.winner === "b" ? 1 : null,
      next: m.next && { match: m.next.match, side: m.next.side === "a" ? 0 : 1 }, paused: !!g?.paused,
      game: m.state === "playing" && g ? gameView({ ...m, g }, meOf(m)) : null, log: m.log ?? [] })) };
    return { t: "state", now: Date.now() + OFFSET, seq, code: room.code, phase: room.phase, hostPid: room.hostPid, settings: room.settings, people: room.people, bracket,
      champion: room.champion, watchers: room.people.filter((p) => p.role === "spectator").length, claims: [],
      you: { pid: "p0", role: person("p0").role, isHost: true }, round: { started: room.round, nextStartAt: room.nextStartAt } };
  }
  const cue = (type, extra = {}) => emit("cue", { t: "cue", seq, type, at: Date.now() + OFFSET, ...extra });
  const push = (...cues) => { seq++; cues.forEach(([ty, ex]) => cue(ty, ex)); emit("state", stateMsg()); };
  const env = { cfg, OFFSET, at, push, person, endMatch: (...a) => endMatch(...a), opt: (k) => room.settings.options.find((o) => o.key === k)?.value };
  const mocks = { make10: createMock10(env), wordquiz: createMockWordquiz(env) };

  // ---- 試合 ----
  function newRound(m) {
    if (mockOf()) return mockOf().start(m);
    const g = m.g;
    Object.assign(g, { n: g.n + 1, status: "choosing", sel: { a: null, b: null }, locked: { a: false, b: false }, result: null, paused: false, deadline: Date.now() + OFFSET + T(MOVE_MS) * cfg.speed });
    arm(m);
  }
  function arm(m) {
    if (mockOf()) return mockOf().arm(m);
    const g = m.g, n = g.n;
    clearTimeout(g.dt);
    g.dt = at(g.paused ? 1e9 : (g.deadline - Date.now() - OFFSET) * cfg.speed, () => { if (g.n === n && g.status === "choosing" && !g.paused) timeout(m); });
    for (const s of ["a", "b"]) {
      const who = person(m[s].pid);
      if (who?.bot && !g.locked[s]) at(rnd(1200, 5500), () => { if (g.n === n && g.status === "choosing" && !g.locked[s] && !g.paused) { g.sel[s] = pick(); lock(m, s); } });
      if (who && !who.bot && cfg.auto) at(rnd(700, 2500), () => { if (g.n === n && g.status === "choosing" && !g.locked[s]) { g.sel[s] = pick(); lock(m, s); } });
    }
  }
  function lock(m, s) {
    const g = m.g; g.locked[s] = true;
    if (g.locked.a && g.locked.b) return resolve(m);
    push();
  }
  function timeout(m) {
    for (const s of ["a", "b"]) { if (!m.g.sel[s]) m.g.sel[s] = pick(); m.g.locked[s] = true; }
    resolve(m);
  }
  function resolve(m) {
    const g = m.g, h = [g.sel.a, g.sel.b];
    g.status = "revealing"; clearTimeout(g.dt);
    g.result = h[0] === h[1] ? "draw" : BEATS[h[0]] === h[1] ? "a" : "b";
    push(["reveal", { match: m.id, n: g.n, hands: h, result: g.result }]);
    at(REVEAL_HOLD, () => {
      if (g.result === "draw" && g.drawCount < DRAW_CAP) { g.drawCount++; newRound(m); push(); }
      else endMatch(m, g.result === "draw" ? (Math.random() < 0.5 ? "a" : "b") : g.result, g.result === "draw" ? "coin" : "played");
    });
  }
  function endMatch(m, w, reason) {
    const log = m.log ?? [];
    delete m.g; m.log = log;
    const pid = finish(room.bracket, m.id, w, reason);
    const loser = m[other(w)].pid;
    person(loser).role = "out";
    push(["matchEnd", { match: m.id, winner: pid, loser, reason }], ...(m.next ? [["advance", { match: m.id, pid, to: m.next.match, side: m.next.side === "a" ? 0 : 1 }]] : []));
    const br = room.bracket, r = room.round;
    if (br.matches.filter((x) => x.round === r).every((x) => x.state === "done")) {
      if (r === br.rounds - 1) at(1200, () => { room.phase = "finished"; room.champion = pid; push(["champion", { pid }]); });
      else { room.nextStartAt = Date.now() + OFFSET + ROUND_HOLD; at(ROUND_HOLD, () => startRound(r + 1)); }
    }
  }
  function startRound(r) {
    const br = room.bracket; room.round = r;
    const ready = br.matches.filter((m) => m.round === r && m.state === "ready");
    ready.forEach((m) => { m.state = "playing"; if (mockOf()) mockOf().start(m); else { m.g = { n: 0, drawCount: 0 }; newRound(m); } });
    room.nextStartAt = 0;
    push(["roundStart", { round: r, name: roundName(r, br.rounds) }], ...ready.map((m) => ["matchStart", { match: m.id, a: m.a.pid, b: m.b.pid }]));
  }

  // ---- 部屋 ----
  function draw() {
    const players = room.people.filter((p) => p.role === "player");
    if (players.length < 2) return emit("err", { t: "err", code: "few", msg: "2人以上で始められます" });
    room.phase = "running";
    const br = (room.bracket = makeBracket(players.map((p) => p.pid), cfg.seed++));
    const orderPids = br.order.map((s) => (s < players.length ? br.seeds[s] : null));
    const byes = br.matches.filter((m) => m.reason === "bye");
    for (let i = 0; i < cfg.spec; i++) room.people.push({ pid: `s${i}`, name: `みてる${i + 1}`, color: 3 + i, bot: false, role: "spectator", away: false });
    push(["draw", { order: orderPids }], ...byes.map((m) => ["bye", { match: m.id, pid: m[m.winner].pid }]));
    at(DRAW_HOLD, () => startRound(0));
  }
  function addBot() {
    const i = room.people.length;
    if (room.people.filter((p) => p.role === "player").length >= 16) return;
    room.people.push({ pid: `p${i}`, name: NAMES[(i - 1) % NAMES.length], color: i % 16, bot: true, role: "player", away: false });
    push();
  }
  function start() {
    reset(); if (wishRole === "spectator") room.people[0].role = "spectator";
    setTimeout(() => { net.status = "open"; emit("status", "open"); emit("hello", { t: "hello", pid: "p0", token: "mock", role: room.people[0].role, isHost: true, now: Date.now() + OFFSET }); push(); }, 30);
    for (let i = 1; i < cfg.n; i++) at(300 + i * 280, addBot);
    for (let i = 0; i < cfg.lspec; i++) at(300 + i * 200, () => { room.people.push({ pid: `l${i}`, name: `みる${i + 1}`, color: 5 + i, bot: false, role: "spectator", away: false }); push(); });
    if (cfg.auto) at(400 + cfg.n * 280 + 1500, draw);
  }

  net.connect = (patch = {}) => { if (patch.name) { myName = patch.name; } wishRole = patch.role ?? wishRole; net.status = "connecting"; emit("status", "connecting"); start(); };
  net.info = async () => ({ isHost: true, publicUrl: null, lanUrl: null, develop: true });
  net.room = async () => ({ code: "MOCK", phase: room?.phase ?? "lobby", count: room?.people.length ?? 0 });
  net.createRoom = async (name) => { if (name) myName = name; return "MOCK"; };
  net.sendIn = (match, data) => {
    const m = room?.bracket?.matches.find((x) => x.id === match), g = m?.g, s = m && meOf(m);
    if (g && s && mockOf()) return mockOf().input(m, s, data);
    if (!g || !s || g.n !== data.n || g.status !== "choosing" || g.paused || g.locked[s]) return;
    if (data.op === "pick" && HANDS.includes(data.hand)) { g.sel[s] = data.hand; push(); }
    else if (data.op === "lock" && g.sel[s]) lock(m, s);
  };
  /** ロビーだけ。本物と同じ規則: 抽選のあとは断る、参加者が16人のとき 観戦者 → 参加者 は断る */
  net.setRole = (role) => {
    const me = person("p0");
    if (room.phase !== "lobby") return emit("err", { t: "err", code: "not_in_lobby", msg: "抽選のあとは、参加・観戦を変えられません" });
    if (!["player", "spectator"].includes(role)) return emit("err", { t: "err", code: "bad_input", msg: "参加・観戦のどちらかを選んでください" });
    if (role === "player" && me.role !== "player" && room.people.filter((p) => p.role === "player").length >= 16) return emit("err", { t: "err", code: "players_full", msg: "参加者がいっぱいです(16人まで)" });
    me.role = role; push();
  };
  net.host = (op, ex = {}) => {
    if (op === "draw") draw();
    else if (op === "setgame") { if (room.phase === "lobby" && ex.action in RULES) { cfg.game = ex.action; room.settings = settingsOf(ex.action); push(); } }
    else if (op === "setopt") { if (room.phase === "lobby" && room.settings.options.some((o) => o.key === ex.key && o.choices.some((c) => c.id === ex.action))) { optVals[ex.key] = ex.action; room.settings = settingsOf(room.settings.game); push(); } }
    else if (op === "again") { reset(); for (let i = 1; i < cfg.n; i++) addBot(); push(); }
    else if (op === "addbot") addBot();
    else if (op === "rmbot" || op === "kick") { room.people = room.people.filter((p) => p.pid !== ex.pid); push(); }
    else if (op === "rule") { const m = room.bracket.matches.find((x) => x.id === ex.match); if (m?.g) { clearTimeout(m.g.dt); endMatch(m, ex.action === "coin" ? (Math.random() < 0.5 ? "a" : "b") : ex.action, ex.action === "coin" ? "coin" : "host"); } }
  };
  // 待機中の学習(study)。本物は {"t":"study"} → {"t":"study","cards":[…]}。単語クイズ以外は []
  net.send = (d) => { if (d?.t === "study") emit("study", { t: "study", cards: mocks.wordquiz && room?.settings.game === "wordquiz" ? mocks.wordquiz.study() : [] }); };
  net.follow = () => {};
  net.claim = () => {};
  net.close = () => { timers.forEach(clearTimeout); };

  // ---- 確認用のつまみ(mock.html から) ----
  const mockResume = (m) => { const g = m.g; g.paused = false; g.deadline = Date.now() + OFFSET + g.remain; person(g.awayPid).away = false; arm(m); push(["back", { match: m.id, pid: g.awayPid }]); };
  net.mock.restart = (n) => { if (n) cfg.n = n; net.close(); start(); };
  net.mock.drop = () => { emit("status", "reconnecting"); setTimeout(() => emit("status", "open"), 2500); };
  net.mock.awayMine = (ms = 5000) => {
    const m = room?.bracket?.matches.find((x) => x.state === "playing" && x.g && meOf(x));
    if (!m || m.g.paused) return;
    const s = meOf(m), g = m.g; g.paused = true; g.remain = Math.max(1000, g.deadline - Date.now() - OFFSET); g.awayPid = m[other(s)].pid;
    person(g.awayPid).away = true; push(["away", { match: m.id, pid: g.awayPid }]); at(ms, () => g.paused && mockResume(m));
  };
  return net;
}
