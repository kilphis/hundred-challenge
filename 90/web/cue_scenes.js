// 場面ごとの演出(何を・どの順で見せるか)。仕組みは cues.js、部品は bracket_fx.js。
// 各場面は ctx.flush() で「止めていた state」を好きな瞬間に反映できる。
import { D, colorOf, roundName } from "./defs.js";
import * as fx from "./bracket_fx.js";
import { sfx } from "./sfx.js";
import { sleep } from "./cues.js";

const shuffled = (n) => { const a = Array.from({ length: n }, (_, i) => i); for (let i = n - 1; i > 0; i--) { const j = (Math.random() * (i + 1)) | 0; [a[i], a[j]] = [a[j], a[i]]; } return a; };
/** 試合の音(と振動)を鳴らしてよいか。規則は audible.js。ctx に無い場面(cues の試写)は鳴らす */
const ok = (ctx, id) => (ctx.audible ? ctx.audible(id) : true);
const nameOf = (bv, pid) => bv.person(pid)?.name ?? "?";

/** 勝者の札が子の位置から親の枠へ飛ぶ(advance / bye 共通) */
async function winnerFly(c, ctx, { short = false } = {}) {
  const { bv, rate } = ctx;
  await ctx.waitState(c.seq);
  const key = bv.keyOf(c.match);
  bv.mask(key);
  ctx.flush();
  const pid = c.pid ?? bv.match(c.match)?.[bv.match(c.match).winner]?.pid;
  if (!pid) { bv.unmask(key); return; }
  const from = bv.pos(bv.sourceKey(c.match, pid)), to = bv.pos(key);
  if (!from || !to) { bv.unmask(key); return; }
  sfx.play(short ? "bye" : "advance");
  await fx.fly(bv, pid, from, to, rate * (short ? 0.6 : 1));
  bv.unmask(key);
  if (!short) { sfx.play("drop"); fx.confetti(bv, to, D.cue.confetti.win, rate); }
  fx.ring(bv, to, colorOf(bv.person(pid)), rate);
}

export const scenes = {
  // 抽選: 札が上から落ちてきて席に座る。不戦の席は空いたまま
  async draw(c, ctx) {
    const { rate } = ctx, order = c.order ?? [];
    ctx.showBoard();
    const bv = ctx.bv;
    const st = (await ctx.waitState(c.seq)) ?? ctx.cur();
    bv.showSkeleton(order.length, st?.people ?? [], order);
    order.forEach((pid, k) => { if (pid == null) bv.mask(`node:r0m${k >> 1}`); });
    ctx.banner("組み合わせ発表!", { kind: "small", ms: 1300, rate });
    sfx.play("round");
    const f = D.cue.fall, seq = shuffled(order.length).filter((k) => order[k] != null);
    const jobs = seq.map((k, i) => {
      setTimeout(() => sfx.play("drop"), (i * f.staggerMs + f.durMs * 0.5) * rate);
      return fx.fallIn(bv, k, order[k], i * f.staggerMs, rate);
    });
    await Promise.all(jobs);
    ctx.flush();
  },

  async roundStart(c, ctx) {
    sfx.play("round");
    ctx.bv.home();
    await ctx.banner(c.name ?? roundName(c.round, ctx.cur()?.bracket?.rounds ?? 1), { sub: "いっせいスタート!", kind: "round", ms: 1500, rate: ctx.rate });
  },

  async matchStart(c, ctx) {
    await ctx.waitState(c.seq);
    ctx.flush(); // 自分の試合なら、ここで対戦の画面になる
    if (ok(ctx, c.match)) { sfx.play("start"); sfx.buzz(30); }
    const pos = ctx.bv.pos(`node:${c.match}`);
    if (ctx.mine(c.match)) await ctx.banner("対戦!", { kind: "small", ms: 800, rate: ctx.rate });
    else if (pos) fx.ring(ctx.bv, pos, "#ff8a3d", ctx.rate);
  },

  async reveal(c, ctx) {
    // 手の公開は、対戦画面が state(match.game)から自分で出す。ここは音と、表の上の合図だけ
    // メイクテンの時間切れ(誰も取れなかった)は、決着の音でなく警告音にする
    if (ok(ctx, c.match)) { if (c.result === "timeout") { sfx.play("warn"); sfx.buzz(60); } else { sfx.play("reveal"); sfx.buzz([20, 40, 60]); } }
    const pos = ctx.bv.pos(`node:${c.match}`);
    if (!ctx.mine(c.match) && pos) fx.ring(ctx.bv, pos, "#7e68e8", ctx.rate);
  },

  async matchEnd(c, ctx) {
    const { bv, rate } = ctx, m = bv.match(c.match);
    if (!m || !c.winner || !c.loser) return;
    if (ctx.mine(c.match)) {
      const won = c.winner === ctx.me;
      sfx.play(won ? "win" : "lose"); sfx.buzz(won ? [40, 30, 40] : 200);
      await ctx.banner(won ? "勝ち!" : "まけ…", { kind: won ? "win" : "lose", ms: 1300, rate });
    } else if (ok(ctx, c.match)) {
      sfx.play("lose");
    }
    const lk = bv.sourceKey(c.match, c.loser), wk = bv.sourceKey(c.match, c.winner);
    await Promise.all([fx.loseShake(bv, lk, rate), fx.winHop(bv, wk, rate)]);
  },

  async advance(c, ctx) { await winnerFly(c, ctx); },
  async bye(c, ctx) { await winnerFly(c, ctx, { short: true }); },

  async champion(c, ctx) {
    const { bv, rate } = ctx;
    await ctx.waitState(c.seq);
    bv.mask("champ");
    ctx.flush();
    bv.home(); bv.fit();
    const pid = c.pid;
    const from = bv.pos(bv.sourceKey(`r${bv.layout().rounds - 1}m0`, pid)), to = bv.pos("champ");
    if (pid && from && to) { sfx.play("advance"); await fx.fly(bv, pid, from, to, rate); }
    bv.unmask("champ");
    sfx.play("champion"); sfx.buzz([60, 40, 60, 40, 200]);
    const col = colorOf(bv.person(pid));
    ctx.banner(`${nameOf(bv, pid)} が優勝!`, { kind: "champion", ms: 3200, rate });
    fx.champPop(bv, rate);
    for (let i = 0; i < 3; i++) { fx.confetti(bv, to, D.cue.confetti.n, rate); fx.ring(bv, to, col, rate); await sleep(500 * rate); }
    await fx.bounceAll(bv, rate);
  },

  // 切断・復帰・不戦敗: 表の上の小さな合図だけ(止まったことは対戦画面の「接続を待っています」が伝える)
  async away(c, ctx) { if (ok(ctx, c.match)) sfx.play("warn"); const p = ctx.bv.pos(`node:${c.match}`); if (p) fx.ring(ctx.bv, p, "#e53935", ctx.rate); },
  async back(c, ctx) { if (ok(ctx, c.match)) sfx.play("join"); const p = ctx.bv.pos(`node:${c.match}`); if (p) fx.ring(ctx.bv, p, "#2eb872", ctx.rate); },
  async forfeit(c, ctx) { if (ok(ctx, c.match)) sfx.play("warn"); const p = ctx.bv.pos(`node:${c.match}`); if (p) fx.ring(ctx.bv, p, "#8d6e63", ctx.rate); },
};
