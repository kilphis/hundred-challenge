// 肉・品目の絵(SVG をコードで作る)。色と形はここだけ。
// shape = 品目ごとの種類(tanshio・karubi…)。同じ品目でも「かたち違い」が3つあり、肉1枚ごとの番号 seed で決まる
// (網の肉は id、大皿は並び順、取り皿は食べた通し番号)。種類を足すときは KIND に3つの描き方を書く。
const ITEM_ICON = {
  tanshio: { shape: "tanshio", fill: "#e8a994", wave: "#fbe3da" },
  karubi: { shape: "karubi", fill: "#c9524a", wave: "#f1a7a0" },
  rosu: { shape: "rosu", fill: "#d9776a", wave: "#f6c4bc" },
  harami: { shape: "harami", fill: "#a83a3a", wave: "#e79a96" },
  hormone: { shape: "hormone", fill: "#e8c99a", wave: "#fbefd9" },
  mino: { shape: "mino", fill: "#efe2c0", wave: "#c9b88e" },
  kimchi: { shape: "kimchi", fill: "#d9432c", wave: "#f59a88" },
  rice: { shape: "rice", fill: "#f4efe9", wave: "#c9c0b6" },
}

// 焼き場の段階の色(生→良→焦)
const STAGE = {
  raw: { label: "生", fill: "#eba895", wave: "#fbe3da", edge: "#c9806b" },
  good: { label: "良", fill: "#9a5a34", wave: "#d8a273", edge: "#6e3b1d" },
  burnt: { label: "焦", fill: "#2b1f19", wave: "#6a5547", edge: "#120c09" },
}

// --- 描き方の部品(viewBox 0 0 48 48) ---
const solid = (d, fill, edge) => `<g fill="${fill}" stroke="${edge}" stroke-width="2.4" stroke-linejoin="round">${d}</g>`
const lines = (d, wave, w = 2, op = 1) => `<g fill="none" stroke="${wave}" stroke-width="${w}" stroke-linecap="round" opacity="${op}">${d}</g>`
const dots = (pts, wave, r = 1.6, op = 1) => `<g fill="${wave}" opacity="${op}">${pts.map(([x, y]) => `<circle cx="${x}" cy="${y}" r="${r}"/>`).join("")}</g>`
// 丸の寄せ集めでふちどり(重なりの内側に線が出ない)
const blob = (cs, fill, edge) =>
  (edge === "none" ? "" : `<g fill="${edge}">${cs.map(([x, y, r]) => `<circle cx="${x}" cy="${y}" r="${r + 1.3}"/>`).join("")}</g>`) +
  `<g fill="${fill}">${cs.map(([x, y, r]) => `<circle cx="${x}" cy="${y}" r="${r}"/>`).join("")}</g>`
// ホルモンの腸: 太い線。ふちは一回り太い線を下に敷く
const tube = (d, fill, wave, edge) =>
  (edge === "none" ? "" : `<path d="${d}" fill="none" stroke="${edge}" stroke-width="14" stroke-linecap="round" stroke-linejoin="round"/>`) +
  `<path d="${d}" fill="none" stroke="${fill}" stroke-width="10.5" stroke-linecap="round" stroke-linejoin="round"/>` +
  `<path d="${d}" fill="none" stroke="${wave}" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" opacity=".85" transform="translate(-1.5 -1.5)"/>`

const KIND = {
  // 牛タン: 薄い丸い切り身。表面のぶつぶつ
  tanshio: [
    (f, w, e) => solid(`<ellipse cx="24" cy="24" rx="19" ry="14"/>`, f, e) + dots([[14, 21], [20, 18], [28, 18], [34, 22], [17, 28], [24, 25], [31, 28], [24, 32]], w, 1.7),
    (f, w, e) => solid(`<ellipse cx="24" cy="24" rx="20" ry="12" transform="rotate(-14 24 24)"/>`, f, e) + dots([[12, 28], [18, 25], [25, 22], [31, 19], [36, 15], [22, 29], [29, 26], [15, 32]], w, 1.7),
    (f, w, e) => solid(`<rect x="6" y="11" width="36" height="26" rx="13"/>`, f, e) + dots([[16, 18], [24, 17], [32, 18], [14, 25], [22, 24], [30, 25], [38, 24], [19, 31], [27, 31]], w, 1.5),
  ],
  // カルビ: 厚い四角い切り身。霜降りの波・斜めの脂・骨つき
  karubi: [
    (f, w, e) => solid(`<path d="M7 13 Q24 8 41 13 L40 36 Q24 41 8 36Z"/>`, f, e) + lines(`<path d="M12 21 q6 -5 12 0 t12 0"/><path d="M12 29 q6 -5 12 0 t12 0"/>`, w, 3),
    (f, w, e) => solid(`<path d="M10 16 L40 9 L42 33 L12 38Z"/>`, f, e) + `<g fill="#f4ece4" stroke="${e === "none" ? "#c9bfb3" : e}" stroke-width="1.6"><circle cx="9" cy="27" r="4.6"/></g>` + lines(`<path d="M18 29 L24 15M25 31 L31 14M32 32 L37 18"/>`, w, 2.6),
    (f, w, e) => solid(`<path d="M8 12 L38 11 Q44 24 38 37 L8 36 Q4 24 8 12Z"/>`, f, e) + lines(`<path d="M12 24 q6 -5 12 0 t10 0"/>`, w, 3) + dots([[15, 17], [25, 16], [33, 18], [16, 31], [27, 31], [34, 29]], w, 1.6),
  ],
  // ロース: 大きく丸い切り身。ふちの脂と霜降りのまだら
  rosu: [
    (f, w, e) => solid(`<path d="M6 26 Q5 12 22 10 Q42 8 43 24 Q43 38 25 39 Q8 40 6 26Z"/>`, f, e) + lines(`<path d="M10 25 Q10 15 22 14 Q37 13 38 24"/>`, w, 2.4, 0.8) + dots([[19, 24], [27, 22], [24, 30], [32, 29], [15, 31]], w, 2.2, 0.85),
    (f, w, e) => solid(`<path d="M7 20 Q10 9 26 10 Q43 12 42 27 Q40 38 22 38 Q6 36 7 20Z"/>`, f, e) + lines(`<path d="M11 21 Q14 14 26 14.5 Q38 16 37 26"/>`, w, 2.4, 0.8) + dots([[17, 22], [24, 26], [31, 23], [20, 31], [30, 31]], w, 2.2, 0.85),
    (f, w, e) => solid(`<ellipse cx="24" cy="24" rx="19" ry="15" transform="rotate(12 24 24)"/>`, f, e) + lines(`<path d="M12 28 Q12 17 24 15 Q35 14 37 22"/>`, w, 2.4, 0.8) + dots([[20, 25], [28, 25], [24, 31], [33, 29], [17, 31], [25, 20]], w, 2, 0.85),
  ],
  // ハラミ: 細長い。筋(繊維)が長手に走る
  harami: [
    (f, w, e) => solid(`<path d="M5 15 L41 7 L44 29 L11 38Z"/>`, f, e) + `<g transform="rotate(-11 24 24)">${lines(`<path d="M9 19 L40 19M9 24 L41 24M9 29 L40 29"/>`, w, 2)}</g>`,
    (f, w, e) => solid(`<path d="M4 21 Q22 8 44 12 L43 30 Q22 36 6 36Z"/>`, f, e) + lines(`<path d="M9 22 Q24 14 40 17M9 28 Q24 21 40 24M10 33 Q24 28 39 29"/>`, w, 2),
    (f, w, e) => solid(`<path d="M5 12 L44 16 L40 36 L4 32Z"/>`, f, e) + `<g transform="rotate(7 24 24)">${lines(`<path d="M8 19 L40 19M8 24 L40 24M8 29 L40 29"/>`, w, 2)}</g>`,
  ],
  // ホルモン: くるっと丸まった腸
  hormone: [
    (f, w, e) => tube("M11 31 C9 14 26 12 26 24 C26 35 39 34 38 18", f, w, e),
    (f, w, e) => tube("M37 19 A13 10 0 1 0 35 31", f, w, e),
    (f, w, e) => tube("M8 31 Q15 11 23 26 T40 21", f, w, e),
  ],
  // ミノ: ぼこぼこの胃袋。ハチの巣の目
  mino: [
    (f, w, e) => blob([[14, 22, 8], [24, 16, 9], [34, 22, 8], [24, 30, 10], [16, 31, 6], [33, 32, 6]], f, e) + dots([], w) + lines(`<circle cx="19" cy="21" r="2.6"/><circle cx="28" cy="20" r="2.6"/><circle cx="24" cy="27" r="2.6"/><circle cx="33" cy="27" r="2.4"/><circle cx="16" cy="29" r="2.4"/>`, w, 1.6),
    (f, w, e) => blob([[12, 26, 7], [21, 17, 8], [32, 16, 8], [37, 27, 7], [26, 32, 9], [15, 34, 5]], f, e) + lines(`<circle cx="20" cy="22" r="2.6"/><circle cx="30" cy="22" r="2.6"/><circle cx="25" cy="29" r="2.6"/><circle cx="14" cy="28" r="2.2"/><circle cx="35" cy="29" r="2.2"/>`, w, 1.6),
    (f, w, e) => blob([[16, 16, 7], [29, 14, 7], [38, 24, 8], [30, 34, 8], [17, 32, 8], [9, 24, 6], [24, 24, 8]], f, e) + lines(`<path d="M16 15 l2 3M29 13 l-1 3M36 22 l-3 1M29 33 l-1 -3M16 31 l3 -1M10 24 l3 0M22 22 l3 3"/>`, w, 1.8),
  ],
  // キムチ: 葉っぱ。白い芯と赤いたれ
  kimchi: [
    (f, w, e) => solid(`<path d="M8 28 Q4 14 18 12 Q24 6 32 12 Q45 14 41 28 Q40 38 28 38 Q14 40 8 28Z"/>`, f, e) + lines(`<path d="M10 28 Q24 21 39 22M17 24 l-3 -6M25 23 l-1 -8M32 22 l3 -6M20 26 l-3 7M29 24 l1 8"/>`, w, 2.2, 0.9) + dots([[14, 33], [34, 32], [22, 34], [37, 17]], w, 1.4, 0.8),
    (f, w, e) => solid(`<path d="M6 22 Q10 10 22 12 Q30 6 38 14 Q46 24 36 34 Q26 42 14 36 Q4 32 6 22Z"/>`, f, e) + lines(`<path d="M9 26 Q22 24 40 20M15 25 l-2 -7M24 24 l0 -9M32 22 l3 -5M20 25 l-2 8M28 23 l2 9"/>`, w, 2.2, 0.9) + dots([[12, 17], [35, 30], [24, 36], [38, 14]], w, 1.4, 0.8),
    (f, w, e) => solid(`<path d="M5 26 Q12 8 30 10 Q44 12 43 24 Q40 38 22 38 Q8 38 5 26Z"/>`, f, e) + lines(`<path d="M8 28 Q24 20 41 20M14 25 l-1 -8M23 22 l1 -9M33 20 l3 -5M17 27 l-2 7M27 23 l2 9"/>`, w, 2.2, 0.9) + dots([[18, 35], [36, 28], [12, 14], [31, 14]], w, 1.4, 0.8),
  ],
  // 白米: おにぎり・丸い山・俵
  rice: [
    (f, w, e) => solid(`<path d="M24 8 Q28 8 41 33 Q43 38 38 38 L10 38 Q5 38 7 33 Q20 8 24 8Z"/>`, f, e) + `<path d="M14 31 L34 31 L38 38 L10 38Z" fill="#26363a"/>` + lines(`<path d="M19 17 l3 2M26 20 l3 1M21 24 l3 1M16 27 l2 -1M30 26 l2 1"/>`, w, 1.8),
    (f, w, e) => solid(`<ellipse cx="24" cy="26" rx="19" ry="14"/>`, f, e) + lines(`<path d="M12 22 l3 2M20 19 l3 1M29 20 l3 2M16 28 l3 1M25 27 l3 2M33 28 l2 -1"/>`, w, 1.8),
    (f, w, e) => solid(`<rect x="7" y="12" width="34" height="24" rx="12"/>`, f, e) + lines(`<path d="M14 19 l3 2M22 18 l3 1M30 19 l3 2M16 27 l3 1M25 26 l3 2M33 27 l2 -1"/>`, w, 1.8),
  ],
}

// 肉1枚の中身(viewBox 0 0 48 48)。seed = 肉ごとの番号(同じ品目の かたち違い を選ぶ)
function meatBody(shape, fill, wave, edge = "none", seed = 0) {
  const k = KIND[shape] || KIND.karubi
  return k[Math.abs(Math.trunc(seed)) % k.length](fill, wave, edge)
}

// 品目のアイコン(投票・結果の一覧用)
function itemIcon(id, size = 44) {
  const d = ITEM_ICON[id] || ITEM_ICON.karubi
  return `<svg class="ico" width="${size}" height="${size}" viewBox="0 0 48 48" aria-hidden="true">${meatBody(d.shape, d.fill, d.wave)}</svg>`
}

// ◎ ○ × の印(色は呼び出し側)
function markIcon(m, size = 26) {
  const body = {
    love: `<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="1.8"/><circle cx="12" cy="12" r="4.8" fill="none" stroke="currentColor" stroke-width="1.8"/>`,
    ok: `<circle cx="12" cy="12" r="8.2" fill="none" stroke="currentColor" stroke-width="1.8"/>`,
    ng: `<path d="M5 5 L19 19 M19 5 L5 19" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"/>`,
  }[m]
  return `<svg width="${size}" height="${size}" viewBox="0 0 24 24" aria-hidden="true">${body}</svg>`
}

const logoSvg = `<svg class="logo" width="34" height="34" viewBox="0 0 34 34" aria-hidden="true"><circle cx="17" cy="17" r="17" fill="#ff6a3d"/><g stroke="#1a1613" stroke-width="2.6" stroke-linecap="round"><path d="M8 12h18M7 17h20M8 22h18"/></g></svg>`
