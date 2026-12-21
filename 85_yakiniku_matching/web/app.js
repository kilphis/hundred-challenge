// 焼肉マッチング クライアント(核・入口・待機)。サーバーの state をそのまま描くだけ(状態はサーバーが持つ)。
// 投票と結果は screens.js、焼き場は grill.js、絵は icons.js。
const $app = document.getElementById("app")
const $top = document.getElementById("top")
const $banner = document.getElementById("banner")

// この「タブ」の持ち主を表す鍵。リロードしても同じ人として戻れる(タブごとに別人)
// (crypto.randomUUID は localhost 以外の http では使えない。--lan で IP から開くと止まるので getRandomValues を使う)
const newKey = () => Array.from(crypto.getRandomValues(new Uint8Array(16)), (b) => b.toString(16).padStart(2, "0")).join("")
const key = sessionStorage.yk_key || (sessionStorage.yk_key = newKey())
const MARKS = [["love", "食べたい"], ["ok", "どちらでも"], ["ng", "食べられない"]]
const AVATARS = ["#ff9a7a", "#f4ece4", "#8ec5e6", "#e8c15a", "#b6d98b", "#d3a6e6", "#f0b6c8", "#8fd3c4", "#e6b17a", "#a9b4f0"]

let items = []
let lanURL = "" // --lan で起動したときの「他の人が開く URL」
let itemById = {}
let state = null
let ws = null
let code = null
let name = localStorage.yk_name || ""
let retry = 0
let screenErr = ""

const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]))
const avatarColor = (i) => AVATARS[i % AVATARS.length]
const avatar = (n, i, size = 40) => `<span class="av" style="width:${size}px;height:${size}px;background:${avatarColor(i)};font-size:${size * 0.45}px">${esc([...n][0] || "?").toUpperCase()}</span>`

async function boot() {
  lanURL = (await (await fetch("/api/info")).json()).lan
  items = await (await fetch("/api/items")).json()
  itemById = Object.fromEntries(items.map((i) => [i.id, i]))
  const h = location.hash.slice(1).toUpperCase()
  if (sessionStorage.yk_room && sessionStorage.yk_name) {
    // リロード: 前の部屋へ戻る
    code = sessionStorage.yk_room
    name = sessionStorage.yk_name
    connect()
  } else {
    renderTop(h)
  }
}

// ---------- 見出し(上のバー) ----------
function header(right = "", leave = false) {
  $top.innerHTML = `<header class="hd"><div class="wrap hd-in">
    <div class="brand">${logoSvg}<b>焼肉マッチング</b></div>
    <div class="hd-r">${right}${leave ? `<button class="ghost sm" id="leave">退室</button>` : ""}</div></div></header>`
  const l = document.getElementById("leave")
  if (l) l.onclick = () => leaveRoom()
}

// ---------- 入口 ----------
function renderTop(prefill = "") {
  $app.dataset.screen = "top"
  header(`<span class="mute">day85 ・ テーマ「マッチング」</span>`)
  $app.innerHTML = `<div class="wrap home">
    <section class="hero">
      <span class="pill">みんなで集めて、自動で決める</span>
      <h1>食べたいものを<br>持ち寄って、<br><em>注文</em>を決めよう。</h1>
      <p class="lead">各自が◎○×を選ぶだけ。×が1人でもいる品は外れて、◎の多い順に並びます。</p>
      <div class="legend">
        <span class="lg"><i class="mk love">${markIcon("love", 22)}</i>食べたい</span>
        <span class="lg"><i class="mk ok">${markIcon("ok", 22)}</i>どちらでも</span>
        <span class="lg"><i class="mk ng">${markIcon("ng", 22)}</i>食べられない</span>
      </div>
    </section>
    <section class="panel entry">
      <label class="fl" for="name">あなたの名前(12文字まで)</label>
      <input id="name" maxlength="12" placeholder="ニックネーム" value="${esc(name)}">
      <button class="primary lg" id="create">部屋をつくる</button>
      <div class="or"><span>または</span></div>
      <label class="fl" for="code">部屋コード(6文字)</label>
      <div class="row"><input id="code" class="codein" maxlength="6" placeholder="K7M2QX" value="${esc(prefill)}"><button class="ghost" id="join">入る</button></div>
      <p class="note">同じPCの別タブで同じURLを開くと、参加者として入れます。</p>
      <p class="err" id="err">${esc(screenErr)}</p>
    </section></div>
    <div class="wrap steps">
      <div><span class="n">1</span><b>部屋をつくる</b><small>6文字のコードとURLが出ます</small></div>
      <div><span class="n">2</span><b>各自が選ぶ</b><small>結果を開くまで他人の票は見えません</small></div>
      <div><span class="n">3</span><b>ホストが結果を開く</b><small>注文の順番が全員に同時に出ます</small></div>
    </div>`
  const err = (m) => (document.getElementById("err").textContent = m)
  const getName = () => {
    const n = document.getElementById("name").value.trim()
    if (!n) { err("名前を入れてください"); return null }
    localStorage.yk_name = n
    return n
  }
  document.getElementById("create").onclick = async () => {
    const n = getName(); if (!n) return
    const r = await fetch("/api/rooms", { method: "POST", body: JSON.stringify({ key }) })
    if (!r.ok) { err(await r.text()); return }
    enter((await r.json()).code, n)
  }
  const join = () => {
    const n = getName(); if (!n) return
    const c = document.getElementById("code").value.trim().toUpperCase()
    if (c.length !== 6) { err("部屋コードは6文字です"); return }
    enter(c, n)
  }
  document.getElementById("join").onclick = join
  document.getElementById("code").onkeydown = (e) => e.key === "Enter" && join()
}

function enter(c, n) {
  code = c; name = n
  sessionStorage.yk_room = c; sessionStorage.yk_name = n
  screenErr = ""
  connect()
}

function leaveRoom(msg = "") {
  sessionStorage.removeItem("yk_room"); sessionStorage.removeItem("yk_name")
  code = null; state = null; screenErr = msg
  if (ws) { ws.onclose = null; ws.close() }
  history.replaceState(null, "", location.pathname)
  $banner.hidden = true
  renderTop()
}

// ---------- 接続(切れたら自動で再接続。つなぎ直すとサーバーが全状態を送り直す) ----------
function connect() {
  const proto = location.protocol === "https:" ? "wss" : "ws"
  ws = new WebSocket(`${proto}://${location.host}/ws/${code}?key=${key}&name=${encodeURIComponent(name)}`)
  let opened = false
  ws.onopen = () => { opened = true; retry = 0; $banner.hidden = true }
  ws.onmessage = (e) => {
    const prev = state
    state = JSON.parse(e.data)
    state._at = Date.now() // 焼き場の肉の経過時間は、受信時刻からこちらで進める
    if (typeof noteEats === "function") noteEats(prev, state)
    render()
    feelAfter(prev, state) // 入室・開始などの音と動き(feel.js)
  }
  ws.onclose = (e) => {
    if (!opened && !state) return leaveRoom("その部屋は見つかりません(コードを確かめてください)")
    if (e.code === 1008) return leaveRoom(e.reason || "切断されました")
    $banner.hidden = false
    setTimeout(connect, Math.min(4000, 400 * 2 ** retry++))
  }
}

const send = (o) => ws && ws.readyState === 1 && ws.send(JSON.stringify(o))
const isHost = () => state.you === state.hostId

// ---------- 描画 ----------
function render() {
  if (!state) return
  history.replaceState(null, "", "#" + state.code)
  const fresh = $app.dataset.screen !== state.phase
  $app.dataset.screen = state.phase
  ;({ lobby: renderLobby, vote: renderVote, result: renderResult, grill: renderGrill })[state.phase](fresh)
}

function renderLobby() {
  const s = state
  const url = `${lanURL || location.origin}/#${s.code}`
  header(isHost() ? "あなたはホストです" : `<span class="mute">ホストが始めるのを待っています</span>`, true)
  const slots = s.members.length < 10 ? `<div class="slot">入室を待っています…</div>` : ""
  $app.innerHTML = `<div class="wrap lobby">
    <section>
      <div class="eyebrow">部屋コード</div>
      <div class="bigcode">${esc(s.code)}</div>
      <p class="lead">参加者には、このURLを開いてもらいます。同じPCの別タブでOKです。</p>
      <div class="row"><input id="url" readonly value="${esc(url)}"><button class="ghost" id="copy">URLをコピー</button></div>
    </section>
    <section class="panel">
      <div class="ph"><b>参加者</b><span class="mute">${s.members.length} / 10人</span></div>
      <ul class="plist">${s.members.map((m, i) => `<li data-mid="${m.id}" class="${m.online ? "" : "off"}">${avatar(m.name, i)}<b>${esc(m.name)}</b>
        ${m.id === s.hostId ? `<span class="tagp host">ホスト</span>` : ""}${m.id === s.you ? `<span class="tagp me">あなた</span>` : ""}${m.bot ? `<span class="tagp bot">ボット</span>${isHost() ? `<button class="xbot" data-rm="${m.id}" title="外す">×</button>` : ""}` : ""}</li>`).join("")}</ul>
      ${slots}
      ${isHost() ? `<div class="row botrow"><button class="ghost" id="addbot" ${s.members.length >= 10 ? "disabled" : ""}>+ ボットを足す</button><span class="mute">人数合わせ。焼き場で食べごろの肉を自分で食べます</span></div>` : ""}
      <button class="primary lg" id="start" ${isHost() && s.members.length >= 1 ? "" : "disabled"}>焼きはじめる</button>
      <p class="note c">「焼きはじめる」を押せるのはホストだけです。押すとすぐ焼き場に移ります。</p>
    </section></div>`
  document.getElementById("copy").onclick = (e) => {
    navigator.clipboard ? (navigator.clipboard.writeText(url), e.target.textContent = "コピーした") : (e.target.textContent = "コピーできません(URLを手で写してください)")
  }
  const ab = document.getElementById("addbot"); if (ab) ab.onclick = () => send({ t: "addbot" })
  document.querySelectorAll("[data-rm]").forEach((b) => (b.onclick = () => send({ t: "rmbot", id: +b.dataset.rm })))
  document.getElementById("start").onclick = () => send({ t: "start" })
}
