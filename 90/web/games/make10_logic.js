// メイクテンの規則(純関数。DOM を知らない)。サーバー src/make10_logic.gleam・src/frac.gleam と同じ規則。
// 同じ表 spec/make10_cases.json を Gleam と JS の両方のテストが読み、移植のずれを検出する。
import { D } from "../defs.js";

const T = D.make10;
const gcd = (a, b) => (b === 0 ? Math.abs(a) : gcd(b, a % b));

/** 分数。約分済み・分母は正・0 は {n:0,d:1} */
export const ofInt = (n) => ({ n, d: 1 });
function make(n, d) {
  if (d === 0) return null;
  const g = gcd(n, d);
  const [n2, d2] = d < 0 ? [-n / g, -d / g] : [n / g, d / g];
  return { n: n2 || 0, d: d2 }; // -0 を 0 に
}
/** op は "+" "-" "*" "/"。ゼロ割と知らない op は null */
export function apply(a, op, b) {
  switch (op) {
    case "+": return make(a.n * b.d + b.n * a.d, a.d * b.d);
    case "-": return make(a.n * b.d - b.n * a.d, a.d * b.d);
    case "*": return make(a.n * b.n, a.d * b.d);
    case "/": return b.n === 0 ? null : make(a.n * b.d, a.d * b.n);
    default: return null;
  }
}
/** "7" / "7/3" / "-7/3" */
export const show = (f) => (f.d === 1 ? String(f.n) : `${f.n}/${f.d}`);
export const isTen = (xs) => xs.length === 1 && xs[0].n === T.target && xs[0].d === 1;

const OPS = ["+", "-", "*", "/"];
const SYMBOL = { "+": "+", "-": "−", "*": "×", "/": "÷" };
export const symbolOf = (op) => SYMBOL[op] ?? op;

/** 札 xs から a・b 番目を取り出し、[x, y, 残り] を返す。同じ札・範囲外は null */
function take2(xs, m) {
  const ok = (i) => Number.isInteger(i) && i >= 0 && i < xs.length;
  if (m.a === m.b || !ok(m.a) || !ok(m.b)) return null;
  return [xs[m.a], xs[m.b], xs.filter((_, i) => i !== m.a && i !== m.b)];
}
function step(xs, m) {
  const t = take2(xs, m);
  if (!t) return null;
  const r = apply(t[0], m.o, t[1]);
  return r && [...t[2], r];
}

/** 合体の記録を順に再生して札(Frac の配列)を返す。3個まで。不正は null */
export function replay(nums, ms) {
  if (ms.length > T.count - 1) return null;
  let xs = nums.map(ofInt);
  for (const m of ms) { xs = step(xs, m); if (!xs) return null; }
  return xs;
}

/** 10 になる合体の記録を1つ(早期終了の深さ優先)。無ければ null */
export function solve(nums) {
  const go = (xs, acc) => {
    if (xs.length === 1) return isTen(xs) ? acc : null;
    for (let a = 0; a < xs.length; a++) for (let b = 0; b < xs.length; b++) {
      if (a === b) continue;
      for (const o of OPS) {
        const m = { a, o, b }, next = step(xs, m);
        const r = next && go(next, [...acc, m]);
        if (r) return r;
      }
    }
    return null;
  };
  return go(nums.map(ofInt), []);
}

/** 解ける4つの数と答え。rand は [0,1) を返す関数。引き直しは retry 回まで、尽きたら fallback */
export function newProblem(rand = Math.random) {
  for (let i = 0; i < T.retry; i++) {
    const nums = Array.from({ length: T.count }, () => T.low + Math.floor(rand() * (T.high - T.low + 1)));
    const answer = solve(nums);
    if (answer) return { nums, answer };
  }
  return { nums: [...T.fallback], answer: solve(T.fallback) };
}

/** 式の文字列。各結果にかっこを付け、最外のかっこだけ外す(例 "(3 + 7) × (1 × 1)")。再生できなければ "" */
export function expr(nums, ms) {
  let xs = nums.map((n) => ({ f: ofInt(n), t: String(n) }));
  for (const m of ms) {
    const t = take2(xs, m);
    const r = t && apply(t[0].f, m.o, t[1].f);
    if (!r) return "";
    xs = [...t[2], { f: r, t: `(${t[0].t} ${symbolOf(m.o)} ${t[1].t})` }];
  }
  if (xs.length !== 1) return "";
  const s = xs[0].t;
  return s.startsWith("(") ? s.slice(1, -1) : s;
}

/** 選びかけの状態 sel = { nums:[札の番号…最大2], op: 演算子|null }。空は emptySel() */
export const emptySel = () => ({ nums: [], op: null });
/**
 * 順不同入力: 数2枚と演算子1つを、どの順でも選ぶと合体する。選んだ数の順が左右(a が左)。
 * tok = { k:"num", i } か { k:"op", o }。戻り値 { sel, merge }。merge は 3つそろった瞬間だけ(そのとき sel は空)。
 * - 数: すでに選んでいれば外す。2枚選び済みなら無視
 * - 演算子: すでに演算子があれば入れ替える
 */
export function tapToken(sel, tok) {
  let { nums, op } = sel;
  if (tok.k === "num") {
    if (nums.includes(tok.i)) nums = nums.filter((i) => i !== tok.i);
    else if (nums.length < 2) nums = [...nums, tok.i];
    else return { sel, merge: null };
  } else {
    op = op === tok.o ? null : tok.o; // 同じ演算子をもう一度で取り消し、別なら入れ替え
  }
  if (nums.length === 2 && op) return { sel: emptySel(), merge: { a: nums[0], o: op, b: nums[1] } };
  return { sel: { nums, op }, merge: null };
}
