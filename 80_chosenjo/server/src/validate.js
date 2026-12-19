// 台紙 JSON の入力検査。不正なら Error(メッセージ) を投げる(ルーターが 400 にする)
import { LIMITS as L } from './config.js';

// 入力の不正。ルーターが 400 にする
export class Bad extends Error {}
export const bad = (m) => { throw new Bad(m); };
const num = (v, lo, hi, name) => {
  if (typeof v !== 'number' || !Number.isFinite(v) || v < lo || v > hi) bad(`${name} が範囲外です`);
};
const oneOf = (v, arr, name) => { if (!arr.includes(v)) bad(`${name} が不正です`); };
const IMG_ID = /^[a-z0-9]{1,24}$/;
const IMG_URL = /^data:image\/(webp|jpeg|png);base64,[A-Za-z0-9+/=]+$/;
const oneChar = (s) => typeof s === 'string' && s.length > 0 && [...s].length === 1;

// 検査して、余計な項目を落とした本文を返す
export function validateNote(n) {
  if (!n || typeof n !== 'object' || Array.isArray(n)) bad('本文がオブジェクトではありません');
  oneOf(n.tpl, ['A', 'B'], 'tpl');
  oneOf(n.cut, ['A', 'B'], 'cut');
  num(n.seed, -L.intMax, L.intMax, 'seed');
  if (!Array.isArray(n.pieces)) bad('pieces が配列ではありません');
  if (n.pieces.length > L.maxPieces) bad(`pieces が多すぎます(最大 ${L.maxPieces})`);
  const pieces = n.pieces.map((p, i) => {
    if (!p || typeof p !== 'object') bad(`pieces[${i}] が不正です`);
    oneOf(p.c, ['A', 'B', 'H'], 'c');
    if (p.c === 'H') {   // 手書き: ch は空か1字、v は imgs の画像 id
      if (p.ch !== '' && !oneChar(p.ch)) bad(`pieces[${i}].ch は1字です`);
      if (typeof p.v !== 'string' || !IMG_ID.test(p.v)) bad(`pieces[${i}].v が不正です`);
    } else {
      if (!oneChar(p.ch)) bad(`pieces[${i}].ch は1字です`);
      num(p.v, 0, L.vMax, 'v');
    }
    num(p.id, 0, L.intMax, 'id');
    num(p.x, L.coordMin, L.coordMax, 'x'); num(p.y, L.coordMin, L.coordMax, 'y');
    num(p.k, L.kMin, L.kMax, 'k'); num(p.dr, L.drMin, L.drMax, 'dr');
    num(p.z, -L.intMax, L.intMax, 'z');
    return { id: p.id, ch: p.ch, v: p.v, c: p.c, x: p.x, y: p.y, k: p.k, dr: p.dr, z: p.z };
  });
  const pull = {};
  if (n.pull !== undefined && n.pull !== null) {
    if (typeof n.pull !== 'object' || Array.isArray(n.pull)) bad('pull が不正です');
    const keys = Object.keys(n.pull);
    if (keys.length > L.pullKeys) bad('pull が多すぎます');
    for (const k of keys) {
      if (!oneChar(k)) bad('pull のキーは1字です');
      num(n.pull[k], 0, L.pullMax, 'pull');
      pull[k] = n.pull[k];
    }
  }
  num(n.nextId ?? 0, 0, L.intMax, 'nextId'); num(n.z ?? 0, -L.intMax, L.intMax, 'z');
  const imgs = {};   // 手書き画像。貼ってある分だけ残す
  if (n.imgs !== undefined && n.imgs !== null) {
    if (typeof n.imgs !== 'object' || Array.isArray(n.imgs)) bad('imgs が不正です');
    const used = new Set(pieces.filter(p => p.c === 'H').map(p => p.v));
    const keys = Object.keys(n.imgs);
    if (keys.length > L.imgsMax) bad(`imgs が多すぎます(最大 ${L.imgsMax})`);
    for (const k of keys) {
      if (!IMG_ID.test(k)) bad('imgs のキーが不正です');
      const u = n.imgs[k];
      if (typeof u !== 'string' || u.length > L.imgBytes || !IMG_URL.test(u)) bad('imgs の画像が不正です');
      if (used.has(k)) imgs[k] = u;
    }
  }
  for (const p of pieces) if (p.c === 'H' && !imgs[p.v]) bad('手書きの画像がありません');
  return { tpl: n.tpl, cut: n.cut, seed: n.seed, pieces, pull, nextId: n.nextId ?? 0, z: n.z ?? 0, imgs };
}

export function validatePassword(pw, required) {
  if (pw === undefined || pw === null || pw === '') {
    if (required) bad('パスワードが必要です');
    return null;
  }
  if (typeof pw !== 'string' || pw.length < L.pwMin || pw.length > L.pwMax) {
    bad(`パスワードは ${L.pwMin}〜${L.pwMax} 文字です`);
  }
  return pw;
}
