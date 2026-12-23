// 参加者 ⇄ 観戦者の選択の検査(localhost のサーバーに対して)。使い方: node tools/sim_roles.mjs [--port 8090]
// 入室の希望(hi の role)/ ロビーでの切り替え(setrole)/ 参加者の上限 / 抽選のあとは変えられない・あとから入ると観戦者
const i = process.argv.indexOf('--port'), port = i < 0 ? 8090 : +process.argv[i + 1];
const http = `http://127.0.0.1:${port}`, wsb = `ws://127.0.0.1:${port}/ws`;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let ng = 0; const ok = (c, m) => { if (!c) { ng++; console.log('  NG', m); } else console.log('  ok', m); };
const room = await (await fetch(`${http}/api/rooms`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ name: 'ホスト', play: true }) })).json();
const open = (token, name, role) => new Promise((res) => {
  const ws = new WebSocket(`${wsb}?code=${room.code}`), c = { ws, st: null, errs: [], role: null };
  ws.onopen = () => ws.send(JSON.stringify(token ? { t: 'hi', token } : { t: 'hi', name, role }));
  ws.onmessage = (e) => { const m = JSON.parse(e.data); if (m.t === 'hello') { c.pid = m.pid; c.tok = m.token ?? token; c.role = m.role; res(c); } if (m.t === 'state') c.st = m; if (m.t === 'err') c.errs.push(m.code); };
});
const roleOf = (c, pid) => c.st?.people.find((p) => p.pid === pid)?.role;
const host = await open(room.token);
const a = await open(null, 'みる', 'spectator'), b = await open(null, 'やる');
ok(a.role === 'spectator', '入室で観戦を選ぶと観戦者');
ok(b.role === 'player', '省略すると参加者');
a.ws.send(JSON.stringify({ t: 'setrole', role: 'player' })); await sleep(300);
ok(roleOf(host, a.pid) === 'player', 'ロビーで 観戦者 → 参加者');
a.ws.send(JSON.stringify({ t: 'setrole', role: 'spectator' })); await sleep(300);
ok(roleOf(host, a.pid) === 'spectator', 'ロビーで 参加者 → 観戦者');
// 上限: ホスト+b+ボットで 16 人にして、観戦者 a が参加者になろうとする
for (let k = 0; k < 14; k++) host.ws.send(JSON.stringify({ t: 'host', op: 'addbot' }));
await sleep(600);
ok(host.st.people.filter((p) => p.role === 'player').length === 16, '参加者が16人(上限)');
a.ws.send(JSON.stringify({ t: 'setrole', role: 'player' })); await sleep(300);
ok(a.errs.includes('players_full') && roleOf(host, a.pid) === 'spectator', '上限のとき 観戦者 → 参加者 は断られる');
const late = await open(null, 'おそい', 'player');
ok(late.role === 'spectator', '席が満員のときは、参加を望んでも観戦者');
b.ws.send(JSON.stringify({ t: 'setrole', role: 'bogus' })); await sleep(200);
ok(b.errs.includes('bad_input'), '知らない役は断られる');
// 抽選のあと
host.ws.send(JSON.stringify({ t: 'host', op: 'draw' })); await sleep(800);
ok(host.st.phase === 'running', '抽選できた');
b.ws.send(JSON.stringify({ t: 'setrole', role: 'spectator' })); await sleep(300);
ok(b.errs.includes('not_in_lobby') && roleOf(host, b.pid) === 'player', '抽選のあとは切り替えられない');
const after = await open(null, 'あと', 'player');
ok(after.role === 'spectator', '抽選のあとに入ると、参加を望んでも観戦者');
console.log(ng ? `NG ${ng} 件` : 'OK'); process.exit(ng ? 1 : 0);
