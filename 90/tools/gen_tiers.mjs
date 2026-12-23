// メイクテンの難易度表を作る。使い方: node tools/gen_tiers.mjs [--stats] [--write]
//   --stats  解の数の分布と段階ごとの組数を出す
//   --write  src/make10_tier_table.gleam を書き出す(生成物。手で編集しない)
// 「解の数」の定義は design_make10.md 第13章。サーバー側 src/make10_tier.gleam の count と同じ規則
// (test/make10_tier_test.gleam が、この表と Gleam の再計算の一致を確かめる)。
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

// 段階の仕切り(解の数 count: <= easy_min なら 難、>= easy なら 易)。defs.gleam の m10_tier_* と同じ値
export const HARD_MAX = 6; // count <= 6 → 難(2)
export const EASY_MIN = 22; // count >= 22 → 易(0)。その間 → 中(1)

const gcd = (a, b) => (b === 0 ? Math.abs(a) : gcd(b, a % b));
const frac = (n, d) => {
  if (d < 0) { n = -n; d = -d; }
  const g = gcd(n, d) || 1;
  return [n / g, d / g];
};
const apply = (x, op, y) => {
  if (op === "+") return frac(x[0] * y[1] + y[0] * x[1], x[1] * y[1]);
  if (op === "-") return frac(x[0] * y[1] - y[0] * x[1], x[1] * y[1]);
  if (op === "*") return frac(x[0] * y[0], x[1] * y[1]);
  if (y[0] === 0) return null;
  return frac(x[0] * y[1], x[1] * y[0]);
};
const OPS = ["+", "-", "*", "/"];

// 式の木 {k:"n",v} | {k:"b",op,l,r} → 交換・結合を畳んだ正準形の文字列
function canon(e) {
  if (e.k === "n") return String(e.v);
  if (e.op === "+" || e.op === "*") {
    const terms = [];
    const walk = (x) => (x.k === "b" && x.op === e.op ? (walk(x.l), walk(x.r)) : terms.push(canon(x)));
    walk(e);
    terms.sort();
    return `${e.op}(${terms.join(",")})`;
  }
  return `${e.op}(${canon(e.l)},${canon(e.r)})`;
}

export function count(nums) {
  const found = new Set();
  const go = (xs) => {
    if (xs.length === 1) {
      if (xs[0].f[0] === 10 && xs[0].f[1] === 1) found.add(canon(xs[0].e));
      return;
    }
    for (let a = 0; a < xs.length; a++)
      for (let b = 0; b < xs.length; b++) {
        if (a === b) continue;
        for (const op of OPS) {
          const f = apply(xs[a].f, op, xs[b].f);
          if (!f) continue;
          const rest = xs.filter((_, i) => i !== a && i !== b);
          go([...rest, { f, e: { k: "b", op, l: xs[a].e, r: xs[b].e } }]);
        }
      }
  };
  go(nums.map((v) => ({ f: [v, 1], e: { k: "n", v } })));
  return found.size;
}

export const tierOf = (c) => (c <= 0 ? -1 : c <= HARD_MAX ? 2 : c >= EASY_MIN ? 0 : 1);

export function table() {
  const rows = [];
  for (let a = 1; a <= 9; a++)
    for (let b = a; b <= 9; b++)
      for (let c = b; c <= 9; c++)
        for (let d = c; d <= 9; d++) rows.push({ nums: [a, b, c, d], count: count([a, b, c, d]) });
  return rows;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const rows = table();
  if (process.argv.includes("--stats")) {
    const hist = {};
    rows.forEach((r) => (hist[r.count] = (hist[r.count] ?? 0) + 1));
    console.log("count: 組数");
    Object.keys(hist).map(Number).sort((x, y) => x - y).forEach((k) => console.log(`${k}: ${hist[k]}`));
    const t = [0, 0, 0, 0];
    rows.forEach((r) => t[tierOf(r.count) + 1]++);
    console.log(`解なし ${t[0]} / 易 ${t[1]} / 中 ${t[2]} / 難 ${t[3]} (計 ${rows.length})`);
  }
  if (process.argv.includes("--write")) {
    const key = (n) => n[0] * 1000 + n[1] * 100 + n[2] * 10 + n[3];
    const by = (t) => rows.filter((r) => tierOf(r.count) === t).map((r) => key(r.nums));
    const list = (xs) => xs.map((x, i) => (i % 12 === 0 ? "\n  " : "") + x + ",").join(" ");
    const here = dirname(fileURLToPath(import.meta.url));
    const out = `//// 生成物。手で編集しない。node tools/gen_tiers.mjs --write で作り直す。
//// メイクテンの難易度表: 4つの数を小さい順に並べた 4 桁の整数(例 1158)を、解の数の段階ごとに並べた。
//// 段階の仕切りは defs.m10_tier_hard_max / m10_tier_easy_min。解けない組は含まない。

/// 易(0): 解の数が多い
pub const easy = [${list(by(0))}
]

/// 中(1)
pub const mid = [${list(by(1))}
]

/// 難(2): 解の数が少ない
pub const hard = [${list(by(2))}
]
`;
    writeFileSync(join(here, "..", "src", "make10_tier_table.gleam"), out);
    console.log("wrote src/make10_tier_table.gleam");
  }
}
