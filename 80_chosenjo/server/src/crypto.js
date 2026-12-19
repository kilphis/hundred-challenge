// パスワードのハッシュ(PBKDF2 + salt)。平文は保存しない
import { PBKDF2_ITER, ID_CHARS, ID_LEN } from './config.js';

const b64 = (buf) => btoa(String.fromCharCode(...new Uint8Array(buf)));
const unb64 = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));

async function derive(pw, salt, iter) {
  const key = await crypto.subtle.importKey('raw', new TextEncoder().encode(pw), 'PBKDF2', false, ['deriveBits']);
  return crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt, iterations: iter }, key, 256);
}

export async function hashPassword(pw) {
  const salt = crypto.getRandomValues(new Uint8Array(16));
  return { hash: b64(await derive(pw, salt, PBKDF2_ITER)), salt: b64(salt), iter: PBKDF2_ITER };
}

// 長さの違いや位置で時間が変わらない比較
export async function checkPassword(pw, row) {
  if (!row.pw_hash || typeof pw !== 'string') return false;
  const got = new Uint8Array(await derive(pw, unb64(row.pw_salt), row.pw_iter));
  const want = unb64(row.pw_hash);
  if (got.length !== want.length) return false;
  let d = 0;
  for (let i = 0; i < got.length; i++) d |= got[i] ^ want[i];
  return d === 0;
}

export function newId() {
  const r = crypto.getRandomValues(new Uint8Array(ID_LEN));
  return [...r].map((x) => ID_CHARS[x % ID_CHARS.length]).join('');
}
