// 焼き場。机(大皿・網・席・席の前の取り皿/白米/コップ)・肉・トングを1枚の SVG に描く。机の絵は table.js。
// 肉の段階(生/良/焦)は、サーバーが送る「置いてからの経過」を受信時刻から進めて決める。
// 枚数を数えるのはサーバー(食べた肉は全員から同時に消える)。
// 遊び方: 大皿の肉をつかんで網に乗せる(put)→ 焼けたら自分の取り皿に落とす(eat)。
const GV = { w: 1100, h: 860, cx: 550, cy: 430, r: 205, rx: 430, ry: 350 }
const PUT_MAX = 0.8 // 網に置くとき、ふちから離す(サーバーが許すのは defs.go の PutRadius まで)
const tips = {} // 席ごとのトングの先(最後に食べた肉の位置)
let gSig = { seats: "", meats: "", tongs: "", ware: "", platters: "", platterIds: "" }
let drag = null // つかんでいる肉 { id, x, y, ox, oy }(SVG 座標)
let myChewEnd = 0 // 自分が落として食べた瞬間に決める、もぐもぐの終わり(サーバーの返事を待たずにトングを置く)
const chewing = {} // 席ごとの「いまもぐもぐ中か」(始まり・終わりの瞬間を拾う)

// あと何ミリ秒もぐもぐしているか。食べている間はトングを持てない(サーバーも put/eat を断る。長さは defs.go の ChewMs)
function chewLeft(m) {
  const srv = (m.chew || 0) - (Date.now() - state._at)
  return Math.max(0, srv, m.id === state.you ? myChewEnd - Date.now() : 0)
}
function meChewing() { const m = state.members.find((x) => x.id === state.you); return !!m && chewLeft(m) > 0 }

function stageOf(p, at = state._at) { // at = その肉を含む状態を受け取った時刻
  const age = p.age + (Date.now() - at)
  return age < state.grill.rawMs ? "raw" : age < state.grill.rawMs + state.grill.goodMs ? "good" : "burnt"
}
const pcPos = (p) => [GV.cx + p.x * GV.r, GV.cy + p.y * GV.r]

// 席の並び: 自分が真下、時計回りに他の人
function seatsOf() {
  const ms = state.members, k = ms.findIndex((m) => m.id === state.you)
  const order = [...ms.slice(k), ...ms.slice(0, k)]
  return order.map((m, j) => {
    const a = Math.PI / 2 + (j * 2 * Math.PI) / order.length
    return { m, idx: ms.indexOf(m), x: GV.cx + GV.rx * Math.cos(a), y: GV.cy + GV.ry * Math.sin(a), me: m.id === state.you }
  })
}
// 席から網の中心への単位ベクトル
function dirTo(s) { const dx = GV.cx - s.x, dy = GV.cy - s.y, L = Math.hypot(dx, dy) || 1; return [dx / L, dy / L] }

function noteEats(prev, next) {
  if (!prev || prev.phase !== "grill" || next.phase !== "grill") return
  const left = next.pieces || [] // 最後の1枚を食べると pieces は省略されて届く
  const gone = (prev.pieces || []).filter((p) => !left.some((q) => q.id === p.id))
  for (const m of next.members) {
    const before = prev.members.find((x) => x.id === m.id)
    if (before && m.eaten > before.eaten && gone.length) {
      const g = gone.shift()
      tips[m.id] = pcPos(g)
      if (m.id !== state.you) FEEL.eatOther(m.id, stageOf(g, prev._at)) // 自分の分は、落とした瞬間に鳴らしてある
    }
  }
}

function renderGrill(fresh) {
  const s = state
  header(`${roomTag()}<span class="mute">${s.members.length}人で食事中</span>`, true)
  if (fresh || !document.getElementById("gsvg")) {
    gSig = { seats: "", meats: "", tongs: "", ware: "", platters: "", platterIds: "" }
    for (const k in tips) delete tips[k]
    for (const k in chewing) delete chewing[k]
    myChewEnd = 0
    FEEL.reset()
    $app.innerHTML = `<div class="wrap grill">
      <div class="titlebar"><div><h2 class="h">焼いて、食べる</h2><p class="sub">大皿のお肉をつかんで網へ。焼けたら、自分の取り皿に落とすと食べられます。</p></div>
        <div class="legend sm">${["raw:まだ", "good:食べごろ", "burnt:焦げた"].map((x) => { const [k, l] = x.split(":"); return `<span class="lg"><i class="bd">${STAGE[k].label}</i>${l}</span>` }).join("")}</div></div>
      <div class="stage"><svg id="gsvg" viewBox="0 0 ${GV.w} ${GV.h}" xmlns="http://www.w3.org/2000/svg">
        <defs><radialGradient id="coal" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="#f58a50"/><stop offset=".6" stop-color="#e2551f"/><stop offset="1" stop-color="#a8310f"/></radialGradient>
          <radialGradient id="halo" cx="50%" cy="50%" r="50%"><stop offset=".62" stop-color="#ff6a3d" stop-opacity=".34"/><stop offset="1" stop-color="#ff6a3d" stop-opacity="0"/></radialGradient>
          <clipPath id="gclip"><circle cx="${GV.cx}" cy="${GV.cy}" r="${GV.r - 14}"/></clipPath></defs>
        <circle class="halo" cx="${GV.cx}" cy="${GV.cy}" r="${GV.r * 1.38}" fill="url(#halo)"/>
        <circle cx="${GV.cx}" cy="${GV.cy}" r="${GV.r}" fill="#4a3d35"/>
        <circle cx="${GV.cx}" cy="${GV.cy}" r="${GV.r - 14}" fill="url(#coal)"/>
        <g clip-path="url(#gclip)" stroke="#2a1b14" stroke-width="9">${Array.from({ length: 17 }, (_, i) => { const x = GV.cx - 192 + i * 24; return `<line x1="${x}" y1="${GV.cy - 200}" x2="${x}" y2="${GV.cy + 200}"/>` }).join("")}</g>
        <g id="platters"></g><g id="ware" pointer-events="none"></g><g id="meats"></g><g id="tongs" pointer-events="none"></g><g id="seats"></g><g id="empty" pointer-events="none"></g><rect id="dz" pointer-events="none" x="${GV.cx - 104}" y="${GV.cy + GV.ry - 56}" width="208" height="112" rx="32" fill="none" stroke="#ff6a3d" stroke-width="5" stroke-dasharray="14 10" opacity="0"/><circle id="gz" pointer-events="none" cx="${GV.cx}" cy="${GV.cy}" r="${GV.r + 12}" fill="none" stroke="#ffb37a" stroke-width="6" stroke-dasharray="16 12" opacity="0"/><circle id="dzp" pointer-events="none" r="60" fill="none" stroke="#ff6a3d" stroke-width="5" stroke-dasharray="14 10" opacity="0"/><g id="drag" pointer-events="none"></g><g id="fx" pointer-events="none"></g></svg></div>
      <div class="gbar"><div class="gl"><div class="chips"><b>注文リスト</b>${(s.order || []).map((id) => `<span class="chip">${esc(itemById[id].name)}</span>`).join("")}</div>
          <div class="chips" id="orders"></div></div>
        <div class="row"><button class="primary lg" id="menubtn">注文メニュー</button>${isHost() ? `<button class="ghost lg" id="back">ロビーにもどる</button><button class="ghost lg" id="again">もう一度焼く</button>` : ""}</div></div>
      <aside id="menu" class="menu" hidden></aside></div>`
    document.getElementById("platters").addEventListener("pointerdown", (e) => { // 大皿の肉をつかむ
      const g = e.target.closest("[data-pl]"); if (!g || e.button > 0 || drag) return
      const pl = (state.platters || []).find((x) => x.id === +g.dataset.pl); if (!pl || pl.left <= 0) return
      const [px, py] = svgPt(e)
      if (meChewing()) { e.preventDefault(); FEEL.busy(px, py); return } // もぐもぐ中はトングを持てない
      drag = { id: -pl.id, pl: pl.id, piece: { id: -pl.id, item: pl.item, age: -1e9 }, x: px, y: py, ox: 0, oy: 0, t0: Date.now() }
      e.preventDefault()
      FEEL.grab(drag.piece, px)
      drawMeats(true); drawPlatters(); dragHover(e); updateTongs()
    })
    document.getElementById("meats").addEventListener("pointerdown", (e) => {
      const g = e.target.closest("[data-id]"); if (!g || e.button > 0) return
      const p = state.pieces.find((x) => x.id === +g.dataset.id); if (!p) return
      const [px, py] = svgPt(e), [x, y] = pcPos(p)
      if (meChewing()) { e.preventDefault(); FEEL.busy(px, py); return }
      drag = { id: p.id, x, y, ox: x - px, oy: y - py, t0: Date.now() }
      e.preventDefault()
      FEEL.grab(p, x)
      drawMeats(true); dragHover(e); updateTongs()
    })
    const a = document.getElementById("again"); if (a) a.onclick = () => send({ t: "again" })
    const b = document.getElementById("back"); if (b) b.onclick = () => send({ t: "back" })
  }
  drawSeats(); drawPlatters(); drawMeats(); updateTongs(); drawOrders()
}

function drawSeats() {
  const seats = seatsOf()
  const wsig = seats.map((q) => `${q.m.id}.${q.m.eaten}.${q.m.online}.${(q.m.plate || []).map((t) => t.item + t.stage).join("")}.${q.idx}`).join("|")
  if (wsig !== gSig.ware) { // 席の前の取り皿・白米・コップ(食べるたびに取り皿と白米が変わる)
    gSig.ware = wsig
    document.getElementById("ware").innerHTML = wareSvg(seats)
    const me = seats.find((q) => q.me), dzp = document.getElementById("dzp")
    if (me && dzp) dzp.setAttribute("transform", `translate(${settingOf(me).plate.map((v) => v.toFixed(1)).join(" ")})`)
  }
  const sig = seats.map((q) => `${q.m.id}${q.m.name}${q.m.eaten}${q.m.online}`).join("|")
  if (sig === gSig.seats) return
  gSig.seats = sig
  document.getElementById("seats").innerHTML = seats.map((q) => `
    <g transform="translate(${q.x - 92} ${q.y - 44})" opacity="${q.m.online ? 1 : 0.45}"><g class="sc" id="sc${q.m.id}">
      <rect width="184" height="88" rx="26" fill="#1d1814" stroke="${q.me ? "#ff6a3d" : "#3d342d"}" stroke-width="${q.me ? 4 : 2.5}"/>
      <g class="av"><circle cx="46" cy="44" r="27" fill="${avatarColor(q.idx)}"/>
      <text x="46" y="53" text-anchor="middle" font-size="26" font-weight="800" fill="#1a1613">${esc([...q.m.name][0] || "?").toUpperCase()}</text></g>
      <circle class="chr" cx="46" cy="44" r="33" fill="none" stroke="#ffb37a" stroke-width="5" stroke-linecap="round" pathLength="100" stroke-dasharray="100" transform="rotate(-90 46 44)"/>

      <text x="86" y="39" font-size="24" font-weight="800" fill="#f4ece4">${esc([...q.m.name].slice(0, 7).join(""))}</text>
      <text class="et" x="86" y="67" font-size="19" fill="#b8a99a">食べた ${q.m.eaten}枚</text>
      <text class="mg" x="86" y="68" font-size="20" font-weight="800" fill="#ffb37a">もぐもぐ…</text></g></g>`).join("")
  FEEL.seatsDrawn(seats)
  chewTick(true) // 描き直した席に、もぐもぐの印を付け直す
}

// もぐもぐ: 席のアバターが噛み、輪がトングを持てるまでの残りを示す。トングは手元に引っ込める(updateTongs)
function chewTick(redraw) {
  if (!state || state.phase !== "grill" || !document.getElementById("seats")) return
  let changed = false
  for (const m of state.members) {
    const left = chewLeft(m), on = left > 0, was = !!chewing[m.id]
    if (on !== was) { changed = true; chewing[m.id] = on; if (!on && m.id === state.you) FEEL.gulp() }
    const el = document.getElementById("sc" + m.id)
    if (!el || (!redraw && on === was && el.classList.contains("chewing") === on)) continue
    el.classList.toggle("chewing", on)
    if (on) { const all = state.grill.chewMs; el.style.setProperty("--cd", all + "ms"); el.style.setProperty("--cdl", -(all - left) + "ms") }
  }
  document.body.classList.toggle("chewing", !!chewing[state.you])
  if (changed) updateTongs()
}
setInterval(() => chewTick(false), 100)

// lifted = つかんで持ち上げている肉(影つき・少し大きい)。ret = 席の外に落として元の場所へ戻っている最中
function meatSvg(p, x, y, lifted) {
  const st = STAGE[stageOf(p)], shape = ITEM_ICON[p.item].shape, rot = ((p.id * 37) % 70) - 35
  const ld = !lifted && FEEL.landing(p.id)
  const cls = "pc" + (lifted ? " lift" + (Date.now() - drag.t0 < 250 ? " fresh" : "") : "") + (ld ? " ret" : "")
  const sty = ld ? ` style="--fx:${ld.dx.toFixed(0)}px;--fy:${ld.dy.toFixed(0)}px"` : ""
  const shadow = lifted ? `<ellipse class="shd" cx="12" cy="50" rx="48" ry="17" fill="#000" opacity=".32"/>` : ""
  return `<g data-id="${p.id}" class="${cls}"${sty} transform="translate(${x} ${y})">${shadow}<g class="lf">
    <g transform="rotate(${rot}) translate(-35 -35) scale(1.46)">${meatBody(shape, st.fill, st.wave, st.edge, p.id)}</g>
    <rect x="22" y="-44" width="28" height="28" rx="8" fill="#f4ece4"/><text x="36" y="-23" text-anchor="middle" font-size="19" font-weight="800" fill="#1a1613">${st.label}</text></g></g>`
}

function drawMeats(force) {
  const ps = state.pieces || []
  if (drag && !drag.pl && !ps.some((p) => p.id === drag.id)) endDrag() // 他の人が先に食べた
  FEEL.stages(ps) // 新しい肉・食べごろ・焦げ・ぜんぶ食べた(音と粒)
  const stock = platterStock()
  const sig = ps.map((p) => p.id + stageOf(p)).join("|") + (drag ? "d" + drag.id : "") + "L" + stock
  if (sig === gSig.meats && !force) return
  gSig.meats = sig
  document.getElementById("meats").innerHTML = ps.filter((p) => !drag || p.id !== drag.id).map((p) => { const [x, y] = pcPos(p); return meatSvg(p, x, y) }).join("")
  const dp = drag && (drag.pl ? drag.piece : ps.find((p) => p.id === drag.id))
  document.getElementById("drag").innerHTML = dp ? meatSvg(dp, drag.x, drag.y, true) : ""
  document.getElementById("empty").innerHTML = ps.length ? "" : stock
    ? `<text x="${GV.cx}" y="${GV.cy + 8}" text-anchor="middle" font-size="28" font-weight="800" fill="#b8a99a">網があいてるよ。大皿から乗せよう</text>`
    : `<text class="gone" x="${GV.cx}" y="${GV.cy + 8}" text-anchor="middle" font-size="34" font-weight="800" fill="#f4ece4">ぜんぶ食べた!</text>`
}

const platterStock = () => (state.platters || []).reduce((a, p) => a + p.left, 0) // 大皿に残っている肉の枚数

// 大皿: 皿が入れ替わったとき(焼きはじめ・もう一度焼く)だけ「運ばれてくる」動きから作り直し、あとは肉の山だけ描き直す
function drawPlatters() {
  const box = document.getElementById("platters"); if (!box) return
  const pls = state.platters || [], ids = pls.map((p) => p.id).join(",")
  if (ids !== gSig.platterIds) { // 皿の顔ぶれが変わった: 下がった皿は消し、届いた皿だけ「運ばれてくる」動きで足す
    gSig.platterIds = ids; gSig.platters = ""
    box.querySelectorAll("[data-w]").forEach((g) => { if (!pls.some((p) => p.id === +g.dataset.w)) g.remove() })
    const added = pls.filter((p) => !box.querySelector(`[data-w="${p.id}"]`))
    box.insertAdjacentHTML("beforeend", added.map((p, i) => platterWrap(p, i)).join(""))
    FEEL.serve(added)
  }
  const shown = (pl) => pl.left - (drag && drag.pl === pl.id ? 1 : 0) // つかんでいる1枚は山から減らして見せる
  const sig = pls.map((p) => shown(p)).join("|")
  if (sig === gSig.platters) return
  gSig.platters = sig
  for (const pl of pls) {
    const g = document.getElementById("pb" + pl.id); if (!g) continue
    g.innerHTML = platterBody(pl, shown(pl))
    g.classList.toggle("empty", pl.left <= 0)
  }
}

// ---- ドラッグ&ドロップ(大皿の肉 → 網。網の肉 → 自分の取り皿で食べる) ----
function svgPt(e) {
  const svg = document.getElementById("gsvg"), pt = svg.createSVGPoint()
  pt.x = e.clientX; pt.y = e.clientY
  const q = pt.matrixTransform(svg.getScreenCTM().inverse())
  return [q.x, q.y]
}
function myPlate() { const q = seatsOf().find((s) => s.me); return q && settingOf(q).plate }
// 自分の取り皿の上、または自分の席の枠の上(どちらに落としても食べられる)
function overMySeat(x, y) {
  if (Math.abs(x - GV.cx) < 104 && Math.abs(y - (GV.cy + GV.ry)) < 56) return true
  const p = myPlate()
  return !!p && Math.hypot(x - p[0], y - p[1]) < 64
}
const overGrill = (x, y) => Math.hypot(x - GV.cx, y - GV.cy) < GV.r - 6
function dragHover(e) {
  const dz = document.getElementById("dz"), dzp = document.getElementById("dzp"), gz = document.getElementById("gz")
  if (!dz) return
  const set = (el, on, fill) => { el.setAttribute("opacity", on === null ? 0 : on ? 1 : 0.4); el.setAttribute("fill", on ? fill : "none") }
  if (!drag) { set(dz, null); set(dzp, null); set(gz, null); return }
  const [px, py] = svgPt(e)
  if (drag.pl) { // 大皿の肉: 落とし先は網
    const on = overGrill(px, py)
    FEEL.zone(on); set(dz, null); set(dzp, null); set(gz, on, "rgba(255,179,122,.16)")
    return
  }
  const on = overMySeat(px, py) // 網の肉: 落とし先は自分の取り皿
  FEEL.zone(on); set(gz, null); set(dz, on, "rgba(255,106,61,.22)"); set(dzp, on, "rgba(255,106,61,.22)")
}
function endDrag() {
  drag = null
  FEEL.release()
  const d = document.getElementById("drag"); if (d) d.innerHTML = ""
  dragHover(); updateTongs()
}
window.addEventListener("pointermove", (e) => {
  if (!drag) return
  const [px, py] = svgPt(e)
  drag.x = px + drag.ox; drag.y = py + drag.oy
  const g = document.querySelector("#drag .pc"); if (g) g.setAttribute("transform", `translate(${drag.x} ${drag.y})`)
  dragHover(e); updateTongs()
})
function dropEnd(e, canceled) {
  if (!drag) return
  const [px, py] = svgPt(e), id = drag.id
  if (drag.pl) { // 大皿の肉を網に乗せる。乗った肉はサーバーの全状態で現れる
    const pl = (state.platters || []).find((x) => x.id === drag.pl)
    if (!canceled && pl && pl.left > 0 && overGrill(px, py)) {
      if ((state.pieces || []).length >= state.grill.max) FEEL.full(px, py)
      else {
        let ux = (px - GV.cx) / GV.r, uy = (py - GV.cy) / GV.r
        const L = Math.hypot(ux, uy); if (L > PUT_MAX) { ux *= PUT_MAX / L; uy *= PUT_MAX / L }
        tips[state.you] = [GV.cx + ux * GV.r, GV.cy + uy * GV.r]
        send({ t: "put", id: pl.id, x: +ux.toFixed(3), y: +uy.toFixed(3) })
      }
    }
    endDrag(); drawMeats(true); drawPlatters(); updateTongs()
    return
  }
  const p = state.pieces.find((x) => x.id === id)
  if (!canceled && p && overMySeat(px, py)) {
    tips[state.you] = pcPos(p)
    FEEL.eatMine(stageOf(p)) // 音と粒は落とした瞬間に(サーバーの返事を待たない)
    myChewEnd = Date.now() + state.grill.chewMs
    send({ t: "eat", id }) // 肉は消えたままにして、サーバーの全状態で確定する
    state.pieces = state.pieces.filter((x) => x.id !== id)
  } else if (p) FEEL.putBack(p, drag.x, drag.y) // 席の外・キャンセル: 元の場所へ戻る
  endDrag(); drawMeats(true); chewTick(false); updateTongs()
}
window.addEventListener("pointerup", (e) => dropEnd(e, false))
window.addEventListener("pointercancel", (e) => dropEnd(e, true))

// トング: 持ち手(席→網のふち)と、先の開いた2本(最後に食べた肉の方へ向く)
function updateTongs() {
  const seats = seatsOf()
  const box = document.getElementById("tongs")
  if (!box) return
  const sig = seats.map((q) => q.m.id).join("|")
  if (sig !== gSig.tongs) {
    gSig.tongs = sig
    box.innerHTML = seats.map((q) => {
      const [ux, uy] = dirTo(q), edge = Math.min(100 / Math.abs(ux || 1e-9), 52 / Math.abs(uy || 1e-9)) + 8
      const rx = GV.cx - ux * (GV.r + 6), ry = GV.cy - uy * (GV.r + 6)
      return `<line x1="${q.x + ux * edge}" y1="${q.y + uy * edge}" x2="${rx}" y2="${ry}" stroke="${q.me ? "#ff6a3d" : "#8c7f74"}" stroke-width="10" stroke-linecap="round"/>
        <g class="tg" id="tg${q.m.id}"><circle r="9" fill="#e8e2da"/>
          <g class="pr"><g class="pn"><path d="M0 0 L100 -9 M0 0 L100 9" stroke="#e8e2da" stroke-width="4.5" stroke-linecap="round" fill="none" vector-effect="non-scaling-stroke"/></g></g></g>`
    }).join("")
  }
  for (const q of seats) {
    const [ux, uy] = dirTo(q), rx = GV.cx - ux * (GV.r + 6), ry = GV.cy - uy * (GV.r + 6)
    const rest = !!chewing[q.m.id] // もぐもぐ中: トングを手元に引っ込めて置く
    const t = rest ? [rx + ux * 70, ry + uy * 70] : (drag && q.me) ? [drag.x, drag.y] : tips[q.m.id] || [rx + ux * 150, ry + uy * 150]
    const dx = t[0] - rx, dy = t[1] - ry, L = Math.max(70, Math.min(330, Math.hypot(dx, dy))), a = (Math.atan2(dy, dx) * 180) / Math.PI
    const g = document.getElementById("tg" + q.m.id)
    if (g) {
      g.classList.toggle("drg", !!drag && q.me) // つかんでいる間は遅れずについてくる
      g.classList.toggle("hold", !!drag && q.me) // つかんでいる間はトングの先を閉じる
      g.classList.toggle("rest", rest)
      g.style.transform = `translate(${rx}px,${ry}px) rotate(${a}deg)`
      g.querySelector(".pr").style.transform = `scale(${L / 100},1)`
    }
  }
}

setInterval(() => { if (state && state.phase === "grill" && document.getElementById("meats")) drawMeats() }, 300)
