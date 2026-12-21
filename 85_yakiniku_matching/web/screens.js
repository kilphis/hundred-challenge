// 投票と結果の画面。

const roomTag = () => `<span class="mute">部屋 <b class="mono">${esc(state.code)}</b></span>`

function renderVote() {
  const s = state
  const mine = s.mine || {}
  const done = Object.keys(mine).filter((k) => itemById[k]).length
  const me = s.members.find((m) => m.id === s.you)
  const others = s.members.filter((m) => m.id !== s.you && m.done).length
  header(`${roomTag()}<span class="mute">${esc(me ? me.name : "")} ・ ${s.members.length}人</span>`, true)
  $app.innerHTML = `<div class="wrap">
    <div class="titlebar"><div><h2 class="h">食べたいものを選ぼう</h2><p class="sub">あなたの票は、結果が開くまで他の人には見えません。</p></div>
      <div class="legend sm">${MARKS.map(([m, l]) => `<span class="lg"><i class="mk-t ${m}">${markIcon(m, 20)}</i>${l}</span>`).join("")}</div></div>
    <div class="vgrid">${items.map((i) => `
      <div class="vcard"><div class="vh">${itemIcon(i.id, 46)}<b>${esc(i.name)}</b></div>
        <div class="marks">${MARKS.map(([m, l]) => `<button class="mb ${m}${mine[i.id] === m ? " on" : ""}" data-i="${i.id}" data-m="${m}" aria-label="${l}" ${me && me.done ? "disabled" : ""}>${markIcon(m, 30)}</button>`).join("")}</div></div>`).join("")}</div>
    <div class="panel vbar">
      <div class="vp"><b>${items.length}品中 ${done}品 選択済み</b>
        <div class="prog"><i style="width:${(done / items.length) * 100}%"></i></div>
        <small class="mute">ほかの参加者: ${others}人が確定済み</small></div>
      <div class="row">${isHost() ? `<button class="ghost lg" id="reveal">結果を開く</button>` : ""}
        <button class="${me && me.done ? "ghost" : "primary"} lg" id="confirm">${me && me.done ? "確定を取り消す" : "票を確定する"}</button></div>
    </div></div>`
  $app.querySelectorAll(".mb").forEach((b) => (b.onclick = () => {
    const i = b.dataset.i, m = b.dataset.m
    send({ t: "vote", item: i, mark: mine[i] === m ? "" : m })
  }))
  document.getElementById("confirm").onclick = () => send({ t: me && me.done ? "unconfirm" : "confirm" })
  const r = document.getElementById("reveal"); if (r) r.onclick = () => send({ t: "reveal" })
}

function renderResult() {
  const s = state, res = s.result
  const total = s.members.length
  header(`${roomTag()}<span class="mute">${s.members.map((m) => esc(m.name)).join(" ・ ")}</span>`, true)
  const row = (r, i) => {
    const order = i < state.pickN
    return `<div class="rrow${order ? " ord" : ""}"><span class="rk">${i + 1}</span>${itemIcon(r.item, 46)}<b class="rn">${esc(itemById[r.item].name)}</b>
      <div class="rbar"><div class="track"><i style="width:${(r.love / Math.max(total, 1)) * 100}%"></i></div>
        <small class="mute">◎${r.love}人 ・ ○${r.okay}人</small></div>
      ${order ? `<span class="stamp">注文</span>` : `<span class="stamp ph"></span>`}</div>`
  }
  const ex = res.excluded.map((r) => `<div class="xrow"><i class="mk ng">${markIcon("ng", 24)}</i><div><b>${esc(itemById[r.item].name)}</b><small class="mute">${r.ngNames.map(esc).join("、")} が ×</small></div></div>`).join("")
  $app.innerHTML = `<div class="wrap">
    <div class="titlebar"><div><h2 class="h">注文はこの順番</h2><p class="sub">×がいない品を、◎の多い順に並べました。上位${state.pickN}品に「注文」の印が付きます。</p></div>
      ${isHost() ? `<div class="row"><button class="ghost lg" id="back">待機にもどる</button><button class="primary lg" id="grill" ${res.picks.length ? "" : "disabled"}>焼きはじめる</button></div>` : ""}</div>
    <div class="rgrid"><div class="rlist">${res.picks.length ? res.picks.map(row).join("") : `<div class="box">まだ注文になる品がありません(全員の票が足りないか、×が付いています)。</div>`}</div>
      <aside class="panel"><b class="xh">除外された品</b><p class="note">×を付けた人が1人でもいる品です。</p>${ex || `<p class="note">なし</p>`}</aside></div></div>`
  const b = document.getElementById("back"); if (b) b.onclick = () => send({ t: "back" })
  const g = document.getElementById("grill"); if (g) g.onclick = () => send({ t: "grill" })
}
