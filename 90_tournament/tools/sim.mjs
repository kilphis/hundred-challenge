// 疑似クライアント: N 人(人間)+ M 人(ボット)で、組み合わせ → 優勝まで WebSocket で通しで遊ばせて検査する。
// 使い方: node tools/sim.mjs [--port 8090] [--humans 8] [--bots 0] [--drop 1] [--game rps|make10|wordquiz]
//   --game make10  ホストが先に setgame を送り、人間役は make10_logic.js の solve の答えを 1〜5 秒後に段階的に送る。検査に「playing の間 expr/result が null・答えの式が JSON に無い・mine は自分が送った記録だけ・観戦に mine が無い」が加わる
//   --drop 1  選手の1人を試合中に切って、11秒後(猶予の約15秒より前)に token で戻す(切断 → 一時停止 → 再開の確認)
//   --drop 2  選手の1人を試合中に切って、戻らない(猶予のあと不戦敗)。25秒後に token で戻ると観戦者(out)として復帰する
// 検査: 優勝が決まる / 全員が同じ優勝者を見る / 公開前に hands が来ない / mine は自分の手だけ / 一時停止の cue が出る
const arg = (k, d) => { const i = process.argv.indexOf('--' + k); return i < 0 ? d : process.argv[i + 1]; };
const game = arg('game', 'rps'), port = +arg('port', 8090), humans = +arg('humans', 8), bots = +arg('bots', 0), drop = +arg('drop', 0);
const base = `http://127.0.0.1:${port}`, wsBase = `ws://127.0.0.1:${port}/ws`;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const problems = [];
const bad = (m) => { problems.push(m); console.log('  NG', m); };
const HANDS = ['rock', 'scissors', 'paper'];
const M10 = game === 'make10' ? await import('../web/games/make10_logic.js') : null;
const WQ = game === 'wordquiz' ? await import('./sim_wordquiz.mjs') : null; // 人間役と検査は別ファイル

class Client {
  constructor(name) { this.name = name; this.token = null; this.pid = null; this.picks = {}; this.cues = []; this.state = null; this.frames = 0; this.sent = new Set(); this.seenProg = new Set(); this.want = {}; this.lastSteps = {}; this.resentAt = {}; }
  connect(code) {
    return new Promise((resolve) => {
      this.code = code;
      const ws = (this.ws = new WebSocket(`${wsBase}?code=${code}`));
      ws.onopen = () => { ws.send(JSON.stringify(this.token ? { t: 'hi', token: this.token } : { t: 'hi', name: this.name })); };
      ws.onmessage = (e) => { const m = JSON.parse(e.data); if (m.t === 'hello') { this.pid = m.pid; if (m.token) this.token = m.token; this.hb ||= setInterval(() => this.send({ t: 'hb' }), 5000); resolve(); } this.on(m); };
      ws.onerror = () => {};
    });
  }
  /** メイクテンの検査と人間役。solve の答えを 1→2→3 個と段階的に送る(切断中に送れなかった分は戻ってから送り直す) */
  onMake10(mt, g) {
    const key = `${mt.id}:${g.n}`;
    g.progress.forEach((v) => this.seenProg.add(v));
    // 場面用の項目: 玉はその側の合体の回数ぶん減る・HP は need - 相手の勝ち数・段階は 0〜2・自分の玉は自分の問題と記録から作れる値
    if (![0, 1, 2].includes(g.tier)) bad(`${this.name}: tier が不正 ${g.tier}`);
    if (!g.orbs || g.orbs.some((o, i) => o.length !== 4 - g.progress[i])) bad(`${this.name}: orbs の枚数が progress と合わない ${JSON.stringify(g.orbs)} ${JSON.stringify(g.progress)}`);
    if (JSON.stringify(g.hp) !== JSON.stringify([g.need - g.wins[1], g.need - g.wins[0]])) bad(`${this.name}: hp が need - 相手の勝ち数でない ${JSON.stringify(g.hp)} ${JSON.stringify(g.wins)}`);
    const my = g.side === 'b' ? 1 : 0;
    if (g.orbs && g.side !== null && g.mine !== null) {
      const cs = M10.replay(g.nums, g.mine);
      if (!cs || JSON.stringify(cs.map(M10.show)) !== JSON.stringify(g.orbs[my])) bad(`${this.name}: 自分の orbs が nums+mine の再生と違う ${JSON.stringify(g.orbs[my])}`);
    }
    if (g.status === 'playing' && g.orbs) {
      // 相手の最初の4つ(合体前だけ分かる)の答えも JSON に載っていない
      const opp = g.orbs[1 - my];
      if (opp.length === 4 && g.side !== null) {
        const nums = opp.map(Number), oans = M10.solve(nums);
        if (oans && JSON.stringify(mt).includes(M10.expr(nums, oans))) bad(`${this.name}: 相手の答えの式が JSON に載っている ${mt.id}`);
      }
    }
    if (g.status === 'playing') {
      if (g.expr !== null || g.result !== null) bad(`${this.name}: playing なのに expr/result が来た ${mt.id}`);
      const ans = M10.solve(g.nums);
      if (ans && JSON.stringify(mt).includes(M10.expr(g.nums, ans))) bad(`${this.name}: 答えの式が JSON に載っている ${mt.id}`);
      if (JSON.stringify(mt).includes('"answer"')) bad(`${this.name}: answer が JSON に載っている`);
    } else if (g.expr === null || !['a', 'b', 'timeout'].includes(g.result)) bad(`${this.name}: 公開後なのに expr/result が無い ${mt.id}`);
    if (g.side === null && g.mine !== null) bad(`${this.name}: 観戦なのに mine が来た`);
    if (g.side && JSON.stringify(g.mine) !== JSON.stringify(this.lastSteps[key] ?? [])) {
      if (!(this.lastSteps[key] && g.mine.length < this.lastSteps[key].length)) bad(`${this.name}: 自分が送った記録でない mine ${mt.id} n=${g.n}`);
    }
    if (!(g.side && g.status === 'playing' && !g.paused)) return;
    const ans = M10.solve(g.nums);
    const send = (k) => { this.lastSteps[key] = ans.slice(0, k); this.send({ t: 'in', match: mt.id, data: { op: 'steps', n: g.n, steps: ans.slice(0, k) } }); };
    if (!this.sent.has(key)) {
      this.sent.add(key); this.want[key] = 0;
      const t = (drop ? 18000 : 1000) + Math.random() * 4000; // --drop のときは待たせる(相手が先に解き切って試合が終わると、一時停止を確かめられない)
      for (let k = 1; k <= 3; k++) setTimeout(() => { this.want[key] = k; send(k); }, (t * k) / 3);
    } else if (this.want[key] > g.mine.length && Date.now() - (this.resentAt[key] ?? 0) > 1500) {
      this.resentAt[key] = Date.now(); send(this.want[key]); // 切断中に取りこぼした分
    }
  }
  send(o) { if (this.ws && this.ws.readyState === 1) this.ws.send(JSON.stringify(o)); }
  drop() { clearInterval(this.hb); this.hb = null; this.ws.close(); }
  on(m) {
    this.frames++;
    if (m.t === 'cue') this.cues.push(m);
    if (m.t !== 'state') return;
    this.state = m;
    for (const mt of m.bracket?.matches ?? []) {
      const g = mt.game; if (!g) continue;
      if (g.game === 'make10') { this.onMake10(mt, g); continue; }
      if (g.game === 'wordquiz') { WQ.onWordquiz(this, mt, g, bad); continue; }
      if (g.status === 'choosing' && (g.hands !== null || g.result !== null)) bad(`${this.name}: 公開前に hands/result が来た ${mt.id}`);
      if (g.side === null && g.mine !== null) bad(`${this.name}: 観戦なのに mine が来た`);
      if (g.mine !== null && g.mine !== this.picks[`${mt.id}:${g.n}`]) bad(`${this.name}: 自分の手でない mine ${g.mine} (${mt.id} n=${g.n})`);
      if (g.side && g.status === 'choosing' && !g.locked && !g.paused) {
        const key = `${mt.id}:${g.n}`;
        if (!this.sent.has(key)) {
          this.sent.add(key);
          const hand = HANDS[Math.floor(Math.random() * 3)];
          setTimeout(() => { this.picks[key] = hand; this.send({ t: 'in', match: mt.id, data: { op: 'pick', hand, n: g.n } }); setTimeout(() => this.send({ t: 'in', match: mt.id, data: { op: 'lock', n: g.n } }), 80); }, 100 + Math.random() * 700);
        }
      }
    }
  }
}

const info = await (await fetch(`${base}/api/info`)).json();
if (!info.isHost) { console.log('このPCのループバックから実行してください'); process.exit(2); }
const created = await (await fetch(`${base}/api/rooms`, { method: 'POST', body: JSON.stringify({ name: 'ホスト', play: true }) })).json();
console.log('部屋', created.code);
const host = new Client('ホスト'); host.token = created.token;
const cs = [host];
await host.connect(created.code);
for (let i = 1; i < humans; i++) { const c = new Client('人' + i); cs.push(c); await c.connect(created.code); }
for (let i = 0; i < bots; i++) host.send({ t: 'host', op: 'addbot' });
await sleep(600);
if (game !== 'rps') { host.send({ t: 'host', op: 'setgame', action: game }); await sleep(400); }
const lob = host.state;
if (lob.settings.game !== game) bad(`setgame が効いていない game=${lob.settings.game}`);
if (game === 'make10' && (lob.settings.need !== 2 || lob.settings.moveSec !== 45)) bad(`settings が違う ${JSON.stringify(lob.settings)}`);
if (game === 'wordquiz') await WQ.lobby(host, sleep, bad);
console.log(`ロビー: people=${lob.people.length} phase=${lob.phase}`);
if (lob.people.length !== humans + bots) bad(`人数が合わない ${lob.people.length}`);
// 非ホストの host 操作は拒否される
cs[1]?.send({ t: 'host', op: 'draw' }); await sleep(200);
if (cs[1] && host.state.phase !== 'lobby') bad('ホストでない人が draw できた');
const t0 = Date.now();
host.send({ t: 'host', op: 'draw' });

let dropped = null, returned = false;
const deadline = Date.now() + (game !== 'rps' ? 600000 : 240000); // メイクテン・単語クイズは1試合が長い
while (Date.now() < deadline && host.state?.phase !== 'finished') {
  await sleep(300);
  if (drop && !dropped) {
    const c = cs.slice(1).find((c) => (c.state?.bracket?.matches ?? []).some((m) => m.state === 'playing' && m.game && m.game.side));
    if (c) { dropped = c; console.log(`${c.name} を切る`); c.drop(); setTimeout(async () => { await c.connect(created.code); returned = true; console.log(`${c.name} が戻った`); }, drop === 2 ? 25000 : 11000); }
  }
}
while (drop === 2 && dropped && !returned && Date.now() < deadline) await sleep(300); // 不戦敗のあと戻る人を待つ
await sleep(1500);
const st = host.state;
console.log(`phase=${st.phase} champion=${st.champion} 経過=${Math.round((Date.now() - t0) / 1000)}秒`);
if (st.phase !== 'finished' || !st.champion) bad('優勝が決まらなかった');
for (const c of cs) { if (c.state?.champion !== st.champion) bad(`${c.name}: 優勝者の見え方が違う`); }
const ms = st.bracket.matches; const played = ms.filter((m) => m.reason !== 'bye' && m.state === 'done').length;
const n = humans + bots;
if (played !== n - 1) bad(`実戦の試合数 ${played} (期待 ${n - 1})`);
if (!ms.every((m) => m.state === 'done')) bad('終わっていない試合がある');
if (drop) {
  const kinds = host.cues.map((c) => c.type);
  if (!dropped) bad('切る試合が見つからなかった');
  else if (!kinds.includes('away')) bad('away の cue が出ていない');
  else if (drop === 1) {
    if (!kinds.includes('back')) bad('back の cue が出ていない'); else console.log('切断 → 一時停止(away)→ 再開(back)を確認');
    if (!returned) bad('切った人が戻れていない');
    else if (dropped.state?.you.pid !== dropped.pid) bad('戻った人が同じ席でない');
  } else {
    if (!kinds.includes('forfeit')) bad('不戦敗(forfeit)の cue が出ていない'); else console.log('切断 → 猶予のあと不戦敗(forfeit)を確認');
    if (!returned) bad('切った人が戻れていない');
    else if (dropped.state?.you.pid !== dropped.pid || dropped.state?.you.role !== 'out') bad(`不戦敗の人が観戦者(out)として戻れていない ${JSON.stringify(dropped.state?.you)}`); else console.log('不戦敗のあと、同じ pid で観戦者(out)として復帰を確認');
  }
}
if (game === 'wordquiz') WQ.finish(host, ms, bad);
if (game === 'make10') {
  const logs = ms.filter((m) => m.reason === 'played').flatMap((m) => m.log ?? []);
  if (!logs.length || logs.some((r) => !r.expr || !Array.isArray(r.nums?.[0]) || ![0, 1, 2].includes(r.tier) || !['a', 'b', 'timeout'].includes(r.result))) bad('終局後の log の形が違う'); else console.log(`log ${logs.length} 件 OK`);
  if (![1, 2, 3].every((k) => host.seenProg.has(k))) bad(`合体の回数が 1→2→3 と段階的に見えていない ${[...host.seenProg]}`);
  if (!host.cues.some((c) => c.type === 'reveal' && c.game === 'make10' && c.expr && Array.isArray(c.hp) && [0, 1, 2].includes(c.tier))) bad('make10 の reveal cue が出ていない');
}
const seqs = host.cues.map((c) => c.seq); if (seqs.some((s, i) => i && s <= seqs[i - 1])) bad('cue の seq が増えていない');
const types = [...new Set(host.cues.map((c) => c.type))]; console.log('出た cue:', types.join(' '));
cs.forEach((c) => { clearInterval(c.hb); c.ws.close(); });
console.log(problems.length ? `NG ${problems.length} 件` : 'OK');
process.exit(problems.length ? 1 : 0);
