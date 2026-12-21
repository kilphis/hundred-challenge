// 机の上(2026-12-21)。焼き場の SVG は机を真上から見た絵。
// ここは「大皿」と「席の前の取り皿・白米・コップ」の絵と置き場所だけ(SVG の文字列を返す)。
// つかむ・落とす・サーバーとのやりとりは grill.js。数(皿の数・1皿の枚数・取り皿に残す数)は defs.go。
// 色・形・並びはこのファイルの定数だけで変えられる。

// 大皿の置き場(机の四隅)。注文の先頭から順に、左上・右上・左下・右下
const PLATTER_POS = [[108, 84], [992, 84], [108, 772], [992, 772]]
// 皿の上の肉の山: 下の段から順に置く位置。肉が減ると上の段から消える
const PILE = [[-38, 6], [0, 10], [38, 5], [-19, -9], [19, -10], [0, -1]]
// 席の前の並び。網の向きを「前」として、席の枠から前へ depth、横へ(rice/plate/cup)ずらす。横0 はトングの通り道なので空ける
const WARE = { rice: -76, plate: 56, cup: 114, depth: 40 }
const RICE_LV = [1, 0.78, 0.5, 0.25, 0] // 白米の量。食べた肉2枚ごとに1段へる
const RICE_PER = 2
const DRINKS = [ // コップの中身。席の順に割り当てる
  { name: "ウーロン茶", color: "#9a6a35" }, { name: "水", color: "#cfe8f4" }, { name: "コーラ", color: "#3d2318" },
  { name: "ビール", color: "#e9b83c" }, { name: "メロンソーダ", color: "#79d68a" }, { name: "カルピス", color: "#f2eee4" },
]
const CHINA = { rim: "#e9e1d4", edge: "#b5a998", well: "#f6f1e8", line: "#dcd2c2", blue: "#6d8db0" } // 白い陶器

const platterPos = (pl) => PLATTER_POS[pl.slot] || PLATTER_POS[0] // 置き場はサーバーが決める(pl.slot)。皿が下がっても他の皿は動かない
const meatAt = (it, x, y, rot, sc, fill, wave, seed = 0) =>
  `<g transform="translate(${x} ${y}) rotate(${rot}) scale(${sc}) translate(-24 -24)">${meatBody(it.shape, fill, wave, "rgba(0,0,0,.3)", seed)}</g>`

// 大皿1枚の中身(原点が皿の中心)。left = 見せる肉の枚数。札は、上の皿は皿の上、下の皿は皿の下(隣の席の枠を避ける)
function platterBody(pl, left) {
  const ty = platterPos(pl)[1] < GV.cy ? -64 : 64
  const it = ITEM_ICON[pl.item], name = itemById[pl.item].name
  const pile = PILE.slice(0, Math.min(left, PILE.length)).map(([x, y], k) => meatAt(it, x, y, ((k * 47) % 50) - 25, 1.12, it.fill, it.wave, k)).join("")
  return `<ellipse cx="4" cy="10" rx="94" ry="50" fill="#000" opacity=".3"/>
    <ellipse rx="92" ry="49" fill="${CHINA.rim}" stroke="${CHINA.edge}" stroke-width="2.5"/>
    <ellipse rx="79" ry="40" fill="${CHINA.well}" stroke="${CHINA.blue}" stroke-width="2.5"/>
    <ellipse rx="64" ry="31" fill="none" stroke="${CHINA.line}" stroke-width="2"/>
    ${pile}
    <g transform="translate(0 ${ty})"><rect x="-64" y="-17" width="128" height="34" rx="17" fill="#f4ece4"/>
      <text text-anchor="middle" y="7.5" font-size="20" font-weight="800" fill="#1a1613">${esc(name)} ${left > 0 ? "×" + left : "なし"}</text></g>`
}

// 大皿を入れる枠。置き場へ「運ばれてくる」動き(feel.css の serve)はこの外側の g が受け持つ
function platterWrap(pl, i) {
  const [x, y] = platterPos(pl)
  const sx = x < GV.cx ? -300 : 300, sy = y < GV.cy ? -140 : 140
  return `<g data-w="${pl.id}" transform="translate(${x} ${y})"><g class="serve" style="--sx:${sx}px;--sy:${sy}px;--dl:${(0.15 + i * 0.18).toFixed(2)}s"><g class="pb" id="pb${pl.id}" data-pl="${pl.id}"></g></g></g>`
}

// 席の前の並び。q = seatsOf() の1席。皿・白米・コップの中心(SVG 座標)
function settingOf(q) {
  const [ux, uy] = dirTo(q), vx = -uy, vy = ux
  const edge = Math.min(92 / Math.abs(ux || 1e-9), 44 / Math.abs(uy || 1e-9)) + WARE.depth
  const at = (lat) => [q.x + ux * edge + vx * lat, q.y + uy * edge + vy * lat]
  return { plate: at(WARE.plate), rice: at(WARE.rice), cup: at(WARE.cup) }
}

// 取り皿: 最近食べた肉(焼き加減の色のまま)が乗る。置く位置は食べた通し番号で決め、新しい肉が来ても古い肉が動かない
const PLATE_SLOT = [[-9, 5], [8, -5], [3, 10]]
function plateSvg(plate, eaten, me) {
  const meats = plate.map((t, k) => {
    const it = ITEM_ICON[t.item] || ITEM_ICON.karubi, st = STAGE[t.stage] || STAGE.good
    const [x, y] = PLATE_SLOT[(eaten - plate.length + k) % PLATE_SLOT.length]
    return meatAt(it, x, y, ((eaten - plate.length + k) * 53) % 60 - 30, 0.64, st.fill, st.wave, eaten - plate.length + k)
  }).join("")
  return `<circle cx="2" cy="4" r="35" fill="#000" opacity=".28"/>
    <circle r="35" fill="${CHINA.rim}" stroke="${me ? "#ff6a3d" : CHINA.edge}" stroke-width="${me ? 4 : 2.5}"/>
    <circle r="26" fill="${CHINA.well}" stroke="${CHINA.line}" stroke-width="1.8"/>${meats}`
}

// 白米: 上から見た茶碗。盛りは食べた枚数で減る
function riceSvg(eaten) {
  const lv = RICE_LV[Math.min(RICE_LV.length - 1, Math.floor(eaten / RICE_PER))], r = 19 * lv
  const grains = `<g stroke="#e4dccd" stroke-width="1.6" stroke-linecap="round"><path d="M-8 4 l3 -2 M3 8 l3 -1 M-3 -6 l3 2 M8 -3 l2 2"/></g>`
  return `<circle cx="2" cy="4" r="28" fill="#000" opacity=".28"/>
    <circle r="28" fill="#3b5b63" stroke="#2a4046" stroke-width="2.5"/>
    <circle r="22" fill="#26363a"/>
    ${lv > 0 ? `<circle r="${r.toFixed(1)}" fill="#fbf8f2"/><ellipse cx="${(-r * 0.32).toFixed(1)}" cy="${(-r * 0.36).toFixed(1)}" rx="${(r * 0.38).toFixed(1)}" ry="${(r * 0.22).toFixed(1)}" fill="#fff" opacity=".75" transform="rotate(-35 ${(-r * 0.32).toFixed(1)} ${(-r * 0.36).toFixed(1)})"/>${lv > 0.5 ? grains : ""}` : grains}`
}

// コップ: 上から見たグラス。中身の色は席ごと
function cupSvg(idx) {
  const d = DRINKS[idx % DRINKS.length]
  return `<circle cx="1.5" cy="3.5" r="17" fill="#000" opacity=".28"/>
    <circle r="17" fill="#dfe8ee" fill-opacity=".8" stroke="#9fb0bb" stroke-width="2"/>
    <circle r="13" fill="${d.color}"/>
    <path d="M-8 -4 A9 9 0 0 1 -1 -10" stroke="#fff" stroke-opacity=".6" stroke-width="2.4" fill="none" stroke-linecap="round"/>`
}

// 全員の席の前。席の薄さ(オフライン)も席の枠と同じにそろえる
function wareSvg(seats) {
  const at = ([x, y], inner) => `<g transform="translate(${x.toFixed(1)} ${y.toFixed(1)})">${inner}</g>`
  return seats.map((q) => {
    const s = settingOf(q), m = q.m
    return `<g opacity="${m.online ? 1 : 0.45}">${at(s.rice, riceSvg(m.eaten))}${at(s.cup, cupSvg(q.idx))}${at(s.plate, plateSvg(m.plate || [], m.eaten, q.me))}</g>`
  }).join("")
}
