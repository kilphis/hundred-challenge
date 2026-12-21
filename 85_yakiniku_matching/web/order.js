// 注文メニュー(2026-12-21)。焼き場の右から出る引き出し(開いても網は止まらない)と、下の「注文中」の札。
// サーバーは order(品)を受けて列に入れ、少したつと机の空いた置き場へ大皿を届ける(order.go)。
// 画面へは state.orders(注文中の列。in = 届くまでの残りms)・slots(置き場の数)・queueMax(列の上限)・waitMs で届く。数は defs.go。

let menuOpen = false
let oSig = ""

const etaMs = (o) => Math.max(0, o.in - (Date.now() - state._at)) // 残りは受信時刻から画面で進める
const etaText = (o) => (o.in <= 0 ? "置き場待ち" : etaMs(o) <= 0 ? "もうすぐ" : Math.ceil(etaMs(o) / 1000) + "秒")
const whoName = (id) => { const m = state.members.find((x) => x.id === id); return m ? m.name : "" }

// 受信のたびに呼ぶ。構造が変わったときだけ作り直し(ボタンが押している最中に消えないように)、秒数は tickEta が直す
function drawOrders() {
  const box = document.getElementById("orders"), menu = document.getElementById("menu"), btn = document.getElementById("menubtn")
  if (!box || !menu || !btn) return
  if (!menu.dataset.w) { // この画面を作ってから最初の1回だけ配線(画面を作り直すと要素ごと新しくなる)
    menu.dataset.w = "1"; oSig = ""
    btn.onclick = () => { menuOpen = !menuOpen; drawOrders() }
    menu.onclick = (e) => {
      if (e.target.closest("#menux")) { menuOpen = false; drawOrders(); return }
      const b = e.target.closest("[data-i]"); if (b && !b.disabled) send({ t: "order", item: b.dataset.i })
    }
  }
  const ords = state.orders || [], slots = state.slots || 0, qmax = state.queueMax || 0
  const used = (state.platters || []).length, full = ords.length >= qmax
  const sig = [ords.map((o) => o.id + (o.in <= 0 ? "w" : "c")).join(","), used, slots, qmax, menuOpen].join("|")
  if (sig === oSig) return
  oSig = sig
  btn.classList.toggle("on", menuOpen)
  box.innerHTML = ords.length
    ? `<b>注文中</b>${ords.map((o) => `<span class="chip od" title="${esc(whoName(o.by))}が注文">${esc(itemById[o.item].name)}<em data-eta="${o.id}">${etaText(o)}</em></span>`).join("")}`
    : ""
  menu.hidden = !menuOpen
  if (!menuOpen) { menu.innerHTML = ""; return }
  menu.innerHTML = `<div class="mh"><b>注文メニュー</b><button class="xbot" id="menux" aria-label="とじる">×</button></div>
    <p class="mi">頼むと約${Math.round((state.waitMs || 0) / 1000)}秒で、机の空いた置き場に大皿が届きます。<br>置き場 ${used}/${slots}・注文中 ${ords.length}/${qmax}</p>
    ${used >= slots ? `<p class="warn">置き場がいっぱいです。皿の肉が尽きて下がるまで、届いても置き場待ちになります。</p>` : ""}
    ${full ? `<p class="warn">注文中がいっぱいです。皿が届くまで頼めません。</p>` : ""}
    <ul class="mlist">${items.map((i) => `<li>${itemIcon(i.id, 40)}<div><b>${esc(i.name)}</b><small class="mute">${esc(i.kind)}</small></div>
      <button class="ghost" data-i="${i.id}" ${full ? "disabled" : ""}>注文</button></li>`).join("")}</ul>`
}

// 注文中の札の秒数だけを毎秒数え直す
setInterval(() => {
  if (!state || state.phase !== "grill") return
  for (const o of state.orders || []) {
    const e = document.querySelector(`[data-eta="${o.id}"]`)
    if (e) e.textContent = etaText(o)
  }
}, 500)

document.addEventListener("keydown", (e) => { if (e.key === "Escape" && menuOpen) { menuOpen = false; drawOrders() } })
