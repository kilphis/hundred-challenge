// 手触り。つかむ・落とす・食べる・焼けた、のときの動きと粒、それに合わせた音(音の中身は sfx.js)。
// 呼ばれる場所は grill.js(肉・席・トング)と app.js(feelAfter: 画面が変わった直後)。
// 粒や文字は焼き場 SVG の #fx に足して、アニメが終わったら消す。調整する数値は上の定数と feel.css。
const FEEL = (() => {
  const MAX_FX = 70 // 画面に同時に出す粒の上限
  const REACT = { // 食べたときの一言と粒の色
    good: { text: "うまい!", color: "#ff9a5a" },
    raw: { text: "なま…", color: "#9fb4c7" },
    burnt: { text: "にがい…", color: "#8a7a6f" },
  }
  const last = { ids: null, stage: {}, inside: false, eaten: {}, busy: 0 }
  const landed = {} // 肉の id → 網にもどした時刻(ふわっと戻る動きに使う)
  const pan = (x) => Math.max(-1, Math.min(1, (x - GV.cx) / 500))
  const rnd = (a, b) => a + Math.random() * (b - a)
  const seatOf = (mid) => seatsOf().find((q) => q.m.id === mid)

  // #fx に1かたまり足す(中身は SVG 文字列)。ms 後に消す
  function spawn(x, y, inner, ms) {
    const box = document.getElementById("fx"); if (!box) return
    while (box.childNodes.length >= MAX_FX) box.removeChild(box.firstChild)
    const g = document.createElementNS("http://www.w3.org/2000/svg", "g")
    g.setAttribute("transform", `translate(${x} ${y})`)
    g.innerHTML = inner
    box.appendChild(g)
    setTimeout(() => g.remove(), ms)
  }
  const crumbs = (x, y, color, n = 9) => spawn(x, y, Array.from({ length: n }, () => {
    const a = rnd(0, Math.PI * 2), d = rnd(30, 80)
    return `<circle class="cr" r="${rnd(3, 7).toFixed(1)}" fill="${color}" style="--dx:${(Math.cos(a) * d).toFixed(0)}px;--dy:${(Math.sin(a) * d - 18).toFixed(0)}px"/>`
  }).join(""), 700)
  const text = (x, y, s, color) => spawn(x, y, `<text class="pp" text-anchor="middle" font-size="34" fill="${color}">${esc(s)}</text>`, 1100)
  const ring = (x, y, color) => spawn(x, y, `<circle class="rg" r="30" fill="none" stroke="${color}" stroke-width="5"/>`, 650)
  const steam = (x, y, color = "#f4ece4", n = 1, big = 1) => spawn(x, y, Array.from({ length: n }, () =>
    `<circle class="stm" r="${(rnd(7, 12) * big).toFixed(1)}" fill="${color}" style="--dx:${rnd(-26, 26).toFixed(0)}px;animation-delay:${rnd(0, 0.25).toFixed(2)}s"/>`).join(""), 2200)

  function react(x, y, stage) {
    const r = REACT[stage] || REACT.good
    crumbs(x, y, r.color)
    text(x, y - 62, r.text, r.color)
  }

  return {
    // 焼き場に入ったとき(状態をぜんぶ覚え直す。このとき音は鳴らさない)
    reset() { last.ids = null; last.stage = {}; last.inside = false; last.eaten = {} },

    // 大皿が机に運ばれてきた(皿ごとに少しずらして「コトッ」。動きは feel.css の serve)
    serve(pls) { pls.forEach((pl, i) => setTimeout(() => SFX.play("put", { pan: pan((PLATTER_POS[pl.slot] || PLATTER_POS[0])[0]), g: 0.7 }), 650 + i * 180)) },
    // 網がいっぱいで乗せられなかった
    full(x, y) { SFX.play("over"); text(x, y - 40, "網がいっぱい", "#ffb37a") },

    // 肉をつかんだ
    grab(p, x) { SFX.play("grab", { pan: pan(x) }); last.inside = false; document.body.classList.add("dragging") },
    release() { document.body.classList.remove("dragging"); last.inside = false },
    // 自分の席の枠に入った/出た(入った瞬間だけ「ポン」)
    zone(inside) { if (inside && !last.inside) SFX.play("over"); last.inside = inside },

    // 自分が食べた(席に落とした)
    eatMine(stage) {
      const q = seatOf(state.you); if (!q) return
      SFX.play("eat", { stage })
      setTimeout(() => SFX.play("chew"), 420) // 続けて、もぐもぐ
      react(...settingOf(q).plate, stage) // 取り皿のところで
    },
    // もぐもぐが終わった(自分だけ)。「ごくん」で、またトングを持てる合図
    gulp() { SFX.play("gulp") },
    // もぐもぐ中にトングを持とうとした(つかめない。文字は連打しても重ねない)
    busy(x, y) {
      if (Date.now() - last.busy < 500) return
      last.busy = Date.now()
      SFX.play("busy", { pan: pan(x) })
      text(x, y - 30, "もぐもぐ中…", "#ffb37a")
      const el = document.getElementById("sc" + state.you); if (el) { el.classList.remove("shake"); void el.getBBox(); el.classList.add("shake") }
    },
    // 他の人が食べた(受信時)。少し小さく、その人の席の方向から鳴る
    eatOther(mid, stage) {
      const q = seatOf(mid); if (!q) return
      SFX.play("eat", { stage, pan: pan(q.x), g: 0.55 })
      setTimeout(() => SFX.play("chew", { pan: pan(q.x), g: 0.35 }), 420)
      react(...settingOf(q).plate, stage)
    },
    // 席を描き直した直後: 食べた枚数が増えた人の席をぽんと弾ませる
    seatsDrawn(seats) {
      for (const q of seats) {
        const was = last.eaten[q.m.id]
        if (was !== undefined && q.m.eaten > was) { const el = document.getElementById("sc" + q.m.id); if (el) el.classList.add("bump") }
        last.eaten[q.m.id] = q.m.eaten
      }
    },

    // 落とした場所が席でなかった: 肉が元の場所へ飛んで戻る(動きは feel.css の ret)
    putBack(p, fromX, fromY) {
      landed[p.id] = { t: Date.now(), dx: fromX - pcPos(p)[0], dy: fromY - pcPos(p)[1] }
      const [x, y] = pcPos(p)
      setTimeout(() => { SFX.play("put", { pan: pan(x) }); steam(x, y, "#f4ece4", 3) }, 150)
    },
    // meatSvg が使う: 戻っている最中の肉に付ける class と開始位置
    landing(id) {
      const l = landed[id]
      if (!l || Date.now() - l.t > 400) return null
      return l
    },

    // 網の肉が変わるたびに(drawMeats の先頭から): 新しい肉 / 食べごろ / 焦げ / ぜんぶ食べた
    stages(ps) {
      const ids = new Set(ps.map((p) => p.id))
      if (!last.ids) { last.ids = ids; last.stage = Object.fromEntries(ps.map((p) => [p.id, stageOf(p)])); return }
      const fresh = ps.filter((p) => !last.ids.has(p.id))
      if (fresh.length) { SFX.play("place"); for (const p of fresh) { const [x, y] = pcPos(p); steam(x, y, "#f4ece4", 2, 1.3) } }
      for (const p of ps) {
        const s = stageOf(p), was = last.stage[p.id]
        last.stage[p.id] = s
        if (!was || was === s || (drag && drag.id === p.id) || fresh.includes(p)) continue
        const [x, y] = pcPos(p)
        if (s === "good") { SFX.play("ready", { pan: pan(x) }); ring(x, y, "#ffb37a") }
        else { SFX.play("burnt", { pan: pan(x) }); steam(x, y, "#4a403a", 4, 1.6) }
      }
      if (last.ids.size > 0 && ps.length === 0 && platterStock() === 0) SFX.play("finish") // 大皿も空になって、はじめて「ぜんぶ食べた」
      last.ids = ids
    },

    // 0.3 秒ごと: 網の音(連続)の大きさと、肉から立つ湯気
    tick() {
      const ps = state && state.phase === "grill" && state.pieces
      if (!ps || !document.getElementById("gsvg")) return SFX.sizzle(0)
      const W = { raw: 1, good: 0.7, burnt: 0.12 } // 生ほどジュージュー、焦げたら静か
      let lv = 0
      for (const p of ps) {
        const s = stageOf(p), held = drag && drag.id === p.id
        if (!held) lv += W[s]
        if (held || document.hidden) continue
        const r = Math.random(), [x, y] = pcPos(p)
        if (s !== "burnt" && r < (s === "raw" ? 0.4 : 0.28)) steam(x + rnd(-25, 25), y - 6)
        else if (s === "burnt" && r < 0.18) steam(x + rnd(-25, 25), y - 6, "#4a403a")
      }
      SFX.sizzle(Math.min(1, lv / 5))
    },
  }
})()
setInterval(FEEL.tick, 300)

// 画面が変わった直後(app.js の onmessage から)
function feelAfter(prev, st) {
  if (!prev) { if (st.phase === "lobby") SFX.play("join"); return }
  if (prev.phase === "lobby" && st.phase === "grill") SFX.play("start")
  else if (prev.phase === "grill" && st.phase === "lobby") SFX.play("back")
  else if (prev.phase === "lobby" && st.phase === "lobby" && st.members.length > prev.members.length) {
    SFX.play("join")
    for (const m of st.members) if (!prev.members.some((x) => x.id === m.id)) {
      const li = document.querySelector(`.plist li[data-mid="${m.id}"]`); if (li) li.classList.add("pop-in")
    }
  }
}

