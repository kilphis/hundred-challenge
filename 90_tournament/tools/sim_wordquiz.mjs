// sim.mjs の --game wordquiz の分担: 人間役(選択肢をでたらめに1つ押す)と、単語クイズ固有の検査。
// 検査: playing の間 answer/word/result/ms が null・選択肢は4つで重複なし・全員が同じ問題と並びを見る・mine は自分が押した番号だけ(観戦は null)・
//       公開後は answer と word と result がある・終局後の log の形・reveal cue・settings.options と setopt。
let wantForm = null; // --form <mix|en2ja|ja2en|def2en>: 選んだ形式だけが出るか
const shared = new Map(); // `${試合}:${n}` → 最初に見た人の問題(JSON)。全員が同じ問題を見ているかの検査

// 待ち時間の学習(study)の検査: 出題中(切断で止まっている間も)に要求し、あとで公開された語が、その間に返ったカードに入っていないこと
const studied = new Map(); // `${試合}:${n}` → 返ったカードの語の集合
let studyReplies = 0;
const CARD_KEYS = 'word,pos,ja,def';
function checkCards(c, m, bad) {
  studyReplies++;
  if (!Array.isArray(m.cards) || m.cards.length < 1 || m.cards.length > 5) bad(`${c.name}: study の cards の数が違う ${m.cards?.length}`);
  else if (m.cards.some((x) => Object.keys(x).join() !== CARD_KEYS)) bad(`${c.name}: study のカードの形が違う ${JSON.stringify(m.cards[0])}`);
  else if (new Set(m.cards.map((x) => x.word)).size !== m.cards.length) bad(`${c.name}: study のカードに同じ語がある`);
}
function studyAsk(c, key, g, bad) {
  if (!c.wqs) {
    c.wqs = { sent: new Set(), pending: [] };
    c.ws.addEventListener('message', (e) => {
      const m = JSON.parse(e.data);
      if (m.t !== 'study') return;
      checkCards(c, m, bad);
      const k = c.wqs.pending.shift(); // 返事は要求の順に来る
      if (k) { const set = studied.get(k) ?? new Set(); (m.cards ?? []).forEach((x) => set.add(x.word)); studied.set(k, set); }
    });
  }
  const ak = key + (g.paused ? ':paused' : '');
  if (g.status !== 'playing' || c.wqs.sent.has(ak)) return;
  c.wqs.sent.add(ak); c.wqs.pending.push(key);
  c.ws.send(JSON.stringify({ t: 'study' }));
}

/** 試合 mt の game g を、クライアント c が受け取ったとき */
export function onWordquiz(c, mt, g, bad) {
  const key = `${mt.id}:${g.n}`;
  if (!Array.isArray(g.choices) || g.choices.length !== 4 || new Set(g.choices).size !== 4) bad(`${c.name}: 選択肢が4つで重複なしでない ${JSON.stringify(g.choices)}`);
  if (wantForm && wantForm !== 'mix' && g.form !== wantForm) bad(`${c.name}: 出題形式 ${wantForm} を選んだのに ${g.form} が出た`);
  if (g.totalMs !== (g.form === 'def2en' ? 20000 : 12000)) bad(`${c.name}: 形式 ${g.form} の制限時間が違う ${g.totalMs}`);
  if (g.status === 'playing' && !g.paused && g.deadlineAt - g.startAt !== g.totalMs) bad(`${c.name}: deadlineAt - startAt が totalMs と違う`);
  studyAsk(c, key, g, bad);
  if (g.status !== 'playing' && g.word?.word && studied.get(key)?.has(g.word.word)) bad(`${c.name}: 出題中に study が出題語 ${g.word.word} をカードに出した ${key}`);
  const q = JSON.stringify([g.form, g.prompt, g.hint, g.choices]);
  if (!shared.has(key)) shared.set(key, q); else if (shared.get(key) !== q) bad(`${c.name}: 同じ問題の見え方が人によって違う ${key}`);
  if (g.status === 'playing') {
    if (g.answer !== null || g.word !== null || g.result !== null || g.ms !== null) bad(`${c.name}: playing なのに answer/word/result/ms が来た ${key}`);
    const text = JSON.stringify(mt);
    if (/"answer":\d/.test(text) || /"word":\{/.test(text)) bad(`${c.name}: 答えか語の情報が JSON に載っている ${key}`);
  } else {
    if (!Number.isInteger(g.answer) || g.answer < 0 || g.answer > 3 || !g.word?.word || !['a', 'b', 'timeout'].includes(g.result)) bad(`${c.name}: 公開後なのに answer/word/result が足りない ${key}`);
    if ((g.result === 'timeout') !== (g.ms === null)) bad(`${c.name}: ms と result が合わない ${key}`);
  }
  if (g.side === null && g.mine !== null) bad(`${c.name}: 観戦なのに mine が来た`);
  if (g.mine !== null && g.mine !== c.picks[key]) bad(`${c.name}: 自分が押した番号でない mine=${g.mine} (${key})`);
  if (!Array.isArray(g.foul) || g.foul.length !== 2) bad(`${c.name}: foul の形が違う`);
  if (!Number.isInteger(g.startAt) || g.startAt <= 0) bad(`${c.name}: startAt が無い ${key}`);
  else if (!process.argv.includes('--drop') && g.startAt !== (shared.get(key + ':start') ?? (shared.set(key + ':start', g.startAt), g.startAt))) bad(`${c.name}: startAt が人によって違う ${key}`);
  // 人間役: 1問に1回、でたらめに押す(正解を知らないので当たりは 1/4。当たらなければお手つきでロック)
  if (g.side && g.status === 'playing' && !g.paused && !c.sent.has(key)) {
    c.sent.add(key);
    const i = Math.floor(Math.random() * 4);
    setTimeout(() => { c.picks[key] = i; c.send({ t: 'in', match: mt.id, data: { op: 'pick', n: g.n, i } }); }, Math.max(0, g.startAt - Date.now()) + 300 + Math.random() * 1500); // 帯が消えてから
  }
}

/** ロビー: setgame のあと。settings と setopt を確かめる */
export async function lobby(host, sleep, bad) {
  const s = host.state.settings;
  if (s.need !== 3 || s.moveSec !== 12) bad(`settings が違う ${JSON.stringify(s)}`);
  const o = s.options?.find((x) => x.key === 'deck');
  if (!o || !o.choices.length || !o.choices.some((c) => c.id === o.value)) { bad(`settings.options に deck が無い ${JSON.stringify(s.options)}`); return; }
  console.log(`単語帳: ${o.value}(${o.choices.map((c) => c.id).join(' ')})`);
  // 正しい setopt は反映され、知らない値は bad_input で断られる
  const errs = [];
  const tap = (e) => { const m = JSON.parse(e.data); if (m.t === 'err') errs.push(m.code); };
  host.ws.addEventListener('message', tap);
  const want = process.argv.includes('--deck') ? process.argv[process.argv.indexOf('--deck') + 1] : o.choices.at(-1).id; // --deck <id> で帳を指定
  if (!o.choices.some((c) => c.id === want)) { bad(`帳 ${want} が選べない`); return; }
  host.send({ t: 'host', op: 'setopt', key: 'deck', action: want }); await sleep(300);
  if (host.state.settings.options[0].value !== want) bad('setopt が反映されない');
  console.log(`選んだ帳: ${want}(${o.choices.find((c) => c.id === want).label})`);
  host.send({ t: 'host', op: 'setopt', key: 'deck', action: 'no-such-deck' }); await sleep(300);
  if (!errs.includes('bad_input')) bad(`知らない帳が bad_input で断られない ${errs}`);
  // 出題形式(--form で指定。無ければ混ぜる)
  const f = s.options.find((x) => x.key === 'form');
  if (!f || f.value !== 'mix') bad(`出題形式の既定が mix でない ${JSON.stringify(f)}`);
  wantForm = process.argv.includes('--form') ? process.argv[process.argv.indexOf('--form') + 1] : null;
  if (wantForm) {
    host.send({ t: 'host', op: 'setopt', key: 'form', action: wantForm }); await sleep(300);
    const now = host.state.settings.options.find((x) => x.key === 'form');
    if (now.value !== wantForm) bad(`出題形式 ${wantForm} が反映されない(${now.value}。この帳で遊べない形式は選択肢に出ない)`);
    else console.log(`選んだ出題形式: ${wantForm}`);
  }
  // study(ロビー): 要求した人に5枚。形は {word,pos,ja,def}
  const got = []; const sw = (e) => { const m = JSON.parse(e.data); if (m.t === 'study') got.push(m); };
  host.ws.addEventListener('message', sw);
  host.send({ t: 'study' }); await sleep(300);
  host.ws.removeEventListener('message', sw);
  if (got.length !== 1) bad(`ロビーの study の返事が ${got.length} 通`); else { checkCards(host, got[0], bad); if (got[0].cards.length !== 5) bad(`ロビーの study が5枚でない ${got[0].cards.length}`); }
  host.send({ t: 'host', op: 'setopt', key: 'form', action: 'zzz' }); await sleep(300);
  if (errs.filter((e) => e === 'bad_input').length < 2) bad('知らない出題形式が bad_input で断られない');
  host.ws.removeEventListener('message', tap);
}

/** 優勝後: 履歴と cue */
export function finish(host, matches, bad) {
  const logs = matches.filter((m) => m.reason === 'played').flatMap((m) => m.log ?? []);
  if (!logs.length || logs.some((r) => !r.word || !r.ja || !['en2ja', 'ja2en', 'def2en'].includes(r.form) || !['a', 'b', 'timeout'].includes(r.result) || !Array.isArray(r.foul))) bad('終局後の log の形が違う');
  else console.log(`log ${logs.length} 件 OK`);
  if (studyReplies < 4) bad(`study の返事が少なすぎる ${studyReplies}`); else console.log(`study の返事 ${studyReplies} 通 OK(出題語はカードに出ていない)`);
  if (!host.cues.some((c) => c.type === 'reveal' && c.game === 'wordquiz' && Number.isInteger(c.answer) && c.word)) bad('wordquiz の reveal cue が出ていない');
}
