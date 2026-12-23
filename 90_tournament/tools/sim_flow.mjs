// 通しの流れの検査(localhost): 役の切り替え → 抽選 → 途中参加は観戦者 → 待機スロットの study。
// 使い方: node tools/sim_flow.mjs [--port 8090]。終局までは遊ばない(終局までは sim.mjs の分担)。
const i = process.argv.indexOf('--port'), port = i < 0 ? 8090 : +process.argv[i + 1];
const http = `http://127.0.0.1:${port}`, wsb = `ws://127.0.0.1:${port}/ws`;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let ng = 0; const ok = (c, m) => { if (!c) { ng++; console.log('  NG', m); } else console.log('  ok', m); };
const room = await (await fetch(`${http}/api/rooms`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ name: 'ホスト', play: true }) })).json();
const open = (token, name, role) => new Promise((res) => {
  const ws = new WebSocket(`${wsb}?code=${room.code}`), c = { ws, st: null, errs: [], studies: [], name };
  ws.onopen = () => ws.send(JSON.stringify(token ? { t: 'hi', token } : { t: 'hi', name, role }));
  ws.onmessage = (e) => { const m = JSON.parse(e.data); if (m.t === 'hello') { c.pid = m.pid; c.role = m.role; res(c); } if (m.t === 'state') c.st = m; if (m.t === 'err') c.errs.push(m.code); if (m.t === 'study') c.studies.push(m); };
});
const send = (c, m) => c.ws.send(JSON.stringify(m));
const roleOf = (c, pid) => c.st?.people.find((p) => p.pid === pid)?.role;
const host = await open(room.token);
send(host, { t: 'host', op: 'setgame', action: 'wordquiz' }); await sleep(300);
ok(host.st.settings.game === 'wordquiz', '単語クイズを選べた');
const A = await open(null, 'エー', 'spectator'), B = await open(null, 'ビー', 'player'), C = await open(null, 'シー', 'player');
ok(A.role === 'spectator' && B.role === 'player' && C.role === 'player', '入室の希望どおりの役');
send(A, { t: 'setrole', role: 'player' }); send(C, { t: 'setrole', role: 'spectator' }); await sleep(400);
ok(roleOf(host, A.pid) === 'player' && roleOf(host, C.pid) === 'spectator', 'ロビーで A 観戦→参加、C 参加→観戦');
// ロビーの待機スロット: 参加者にも観戦者にも study が返る
send(A, { t: 'study' }); send(C, { t: 'study' }); await sleep(500);
const shape = (c) => c.studies.length === 1 && c.studies[0].cards.length >= 1 && c.studies[0].cards.length <= 5 && c.studies[0].cards.every((x) => Object.keys(x).join() === 'word,pos,ja,def');
ok(shape(A), 'ロビー: 参加者 A に study のカード(1〜5枚・形どおり)');
ok(shape(C), 'ロビー: 観戦者 C に study のカード');
ok(B.studies.length === 0, 'study は要求した人だけに返る(B には来ない)');
send(host, { t: 'host', op: 'addbot' }); await sleep(300);
send(host, { t: 'host', op: 'draw' }); await sleep(1000);
ok(host.st.phase === 'running', '抽選できた');
const seated = host.st.people.filter((p) => p.role === 'player').length;
ok(seated === 4 && roleOf(host, C.pid) === 'spectator', `席は4人(ホスト・A・B・ボット)で、C は観戦のまま(実際 ${seated})`);
// 途中参加
const D = await open(null, 'ディー', 'player');
ok(D.role === 'spectator', '抽選のあとに入った D は、参加を望んでも観戦者');
await sleep(600);
ok(D.st?.bracket?.matches?.length >= 3, 'D も同じ表を受け取る(試合 ' + D.st?.bracket?.matches?.length + ' 件)');
send(D, { t: 'setrole', role: 'player' }); await sleep(300);
ok(D.errs.includes('not_in_lobby') && roleOf(host, D.pid) === 'spectator', 'D は抽選のあと席に着けない');
await sleep(4500); // 試合が始まるまで(ホールド)
send(D, { t: 'study' }); send(C, { t: 'study' }); await sleep(500);
ok(D.studies.length === 1 && shape({ studies: D.studies.slice(0, 1) }), '試合中: 途中参加の観戦者 D に study');
ok(C.studies.length === 2, '試合中: 観戦者 C にも study(計2回)');
const playing = (host.st.bracket.matches ?? []).filter((m) => m.state === 'playing');
ok(playing.length >= 1, `試合が始まっている(${playing.length}試合)`);
console.log(ng ? `NG ${ng} 件` : 'OK'); process.exit(ng ? 1 : 0);
