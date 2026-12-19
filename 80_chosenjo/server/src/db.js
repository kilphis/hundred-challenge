// D1 へのアクセス
import { newId } from './crypto.js';

export async function createNote(db, body, pw) {
  const now = Date.now();
  for (let t = 0; t < 5; t++) {
    const id = newId();
    try {
      await db.batch([
        db.prepare('INSERT INTO notes (id,created_at,updated_at,pw_hash,pw_salt,pw_iter,is_public,latest_ver) VALUES (?,?,?,?,?,?,1,1)')
          .bind(id, now, now, pw?.hash ?? null, pw?.salt ?? null, pw?.iter ?? null),
        db.prepare('INSERT INTO versions (note_id,ver,body,created_at) VALUES (?,1,?,?)').bind(id, JSON.stringify(body), now),
      ]);
      return id;
    } catch (e) {
      if (!/UNIQUE|constraint/i.test(String(e))) throw e; // id 衝突だけ引き直す
    }
  }
  throw new Error('id を発行できませんでした');
}

export const getNoteRow = (db, id) => db.prepare('SELECT * FROM notes WHERE id=?').bind(id).first();

export async function getVersion(db, id, ver) {
  const r = await db.prepare('SELECT ver,body,created_at FROM versions WHERE note_id=? AND ver=?').bind(id, ver).first();
  return r ? { ver: r.ver, created_at: r.created_at, note: JSON.parse(r.body) } : null;
}

export async function addVersion(db, row, body) {
  const ver = row.latest_ver + 1, now = Date.now();
  await db.batch([
    db.prepare('INSERT INTO versions (note_id,ver,body,created_at) VALUES (?,?,?,?)').bind(row.id, ver, JSON.stringify(body), now),
    db.prepare('UPDATE notes SET latest_ver=?, updated_at=? WHERE id=?').bind(ver, now, row.id),
  ]);
  return ver;
}

export async function listVersions(db, id) {
  const r = await db.prepare('SELECT ver,created_at FROM versions WHERE note_id=? ORDER BY ver DESC').bind(id).all();
  return r.results;
}

const LATEST_JOIN = 'FROM notes n JOIN versions v ON v.note_id=n.id AND v.ver=n.latest_ver WHERE n.is_public=1';
const shape = (r) => ({ id: r.id, ver: r.latest_ver, updated_at: r.updated_at, created_at: r.created_at, note: JSON.parse(r.body) });

export async function wall(db, count) {
  const r = await db.prepare(`SELECT n.id,n.latest_ver,n.updated_at,n.created_at,v.body ${LATEST_JOIN} ORDER BY n.updated_at DESC LIMIT ?`).bind(count).all();
  return r.results.map(shape);
}

export async function randomNote(db) {
  const r = await db.prepare(`SELECT n.id,n.latest_ver,n.updated_at,n.created_at,v.body ${LATEST_JOIN} ORDER BY RANDOM() LIMIT 1`).first();
  return r ? shape(r) : null;
}
