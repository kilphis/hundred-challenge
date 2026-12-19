// Workers の入口。/api/* のルーティングだけ(静的アセットは wrangler の assets が配る)
import { WALL_COUNT, LIMITS, BODY_ENV_LIMIT, CORS_ORIGINS } from './config.js';
import { validateNote, validatePassword, Bad, bad } from './validate.js';
import { hashPassword, checkPassword } from './crypto.js';
import * as q from './db.js';

const json = (data, status = 200) =>
  new Response(JSON.stringify(data), { status, headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' } });
const fail = (status, msg) => json({ error: msg }, status);

async function readJson(req) {
  const text = await req.text();
  if (text.length > BODY_ENV_LIMIT) bad('本文が大きすぎます');
  try { return JSON.parse(text); } catch { return bad('JSON として読めません'); }
}
const noteBody = (j) => {
  const body = validateNote(j?.note);
  if (JSON.stringify(body).length > LIMITS.bodyBytes) bad(`本文が大きすぎます(最大 ${LIMITS.bodyBytes} バイト)`);
  return body;
};
// パスワードは X-Password ヘッダか、本文の password から受ける
const pwOf = (req, j) => req.headers.get('x-password') ?? j?.password;

async function route(req, env) {
  const url = new URL(req.url), m = req.method;
  const parts = url.pathname.replace(/^\/api\/?/, '').split('/').filter(Boolean);
  const db = env.DB;
  // 回数制限(wrangler.toml の [[ratelimits]]。無い環境では素通し)
  const ip = req.headers.get('cf-connecting-ip') || 'local';
  const over = async (lim) => lim && !(await lim.limit({ key: ip })).success;
  const isWrite = m === 'POST' || m === 'PUT';
  if (isWrite && (await over(env.WRITE_LIMIT))) return fail(429, '書き置きが続きすぎています。1分ほど待ってください');
  if (parts[2] === 'versions' && (await over(env.PW_LIMIT))) return fail(429, 'パスワードの試行が多すぎます。1分ほど待ってください');

  if (parts[0] === 'notes' && parts.length === 1 && m === 'POST') {
    const j = await readJson(req);
    const body = noteBody(j);
    const pw = validatePassword(j.password, false);
    const id = await q.createNote(db, body, pw ? await hashPassword(pw) : null);
    return json({ id, ver: 1, locked: !!pw }, 201);
  }
  if (parts[0] === 'wall' && m === 'GET') return json({ notes: await q.wall(db, WALL_COUNT) });
  if (parts[0] === 'random' && m === 'GET') {
    const r = await q.randomNote(db);
    return r ? json(r) : fail(404, 'まだ書き置きがありません');
  }
  if (parts[0] === 'notes' && parts[1]) {
    const id = parts[1];
    const row = await q.getNoteRow(db, id);
    if (!row) return fail(404, '見つかりません');
    const locked = !!row.pw_hash;

    if (parts.length === 2 && m === 'GET') {
      const v = await q.getVersion(db, id, row.latest_ver);
      return json({ id, ver: row.latest_ver, locked, created_at: row.created_at, updated_at: row.updated_at, note: v.note });
    }
    if (parts.length === 2 && m === 'PUT') {
      const j = await readJson(req);
      const body = noteBody(j);
      if (!locked) return fail(403, 'パスワード無しの書き置きは上書きできません');
      validatePassword(pwOf(req, j), true);
      if (!(await checkPassword(pwOf(req, j), row))) return fail(401, 'パスワードが違います');
      return json({ id, ver: await q.addVersion(db, row, body) });
    }
    if (parts[2] === 'versions' && m === 'GET') {
      if (!locked) return fail(403, 'パスワード無しの書き置きに過去の版はありません');
      if (!(await checkPassword(pwOf(req, null), row))) return fail(401, 'パスワードが違います');
      if (parts.length === 3) return json({ id, versions: await q.listVersions(db, id) });
      const ver = Number(parts[3]);
      const v = Number.isInteger(ver) ? await q.getVersion(db, id, ver) : null;
      return v ? json({ id, ...v }) : fail(404, 'その版はありません');
    }
  }
  return fail(404, 'そのAPIはありません');
}

// GitHub Pages の静的コピーから呼ばれたときだけ CORS のヘッダを付ける
function cors(req, res) {
  const o = req.headers.get('origin');
  if (!o || !CORS_ORIGINS.includes(o)) return res;
  const h = new Headers(res.headers);
  h.set('access-control-allow-origin', o);
  h.set('access-control-allow-methods', 'GET, POST, PUT, OPTIONS');
  h.set('access-control-allow-headers', 'content-type, x-password');
  h.set('access-control-max-age', '86400');
  h.set('vary', 'origin');
  return new Response(res.body, { status: res.status, headers: h });
}

export default {
  async fetch(req, env) {
    if (req.method === 'OPTIONS') return cors(req, new Response(null, { status: 204 }));
    try {
      return cors(req, await route(req, env));
    } catch (e) {
      if (e instanceof Bad) return cors(req, fail(400, e.message));
      console.error(e);
      return cors(req, fail(500, 'サーバーの内部エラー'));
    }
  },
};
