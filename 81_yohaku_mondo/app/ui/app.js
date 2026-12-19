// 画面: アドレス欄・iframe のページ・右の疑問一覧。Rust とは invoke / "claude" イベント、ページとは postMessage。
const T = window.__TAURI__
const invoke = T.core.invoke
const D = window.DEFS
const $ = (s) => document.querySelector(s)
const esc = (s) => String(s ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c])

const S = {
  page: null, // 開いている HTML の絶対パス
  title: "",
  data: { page: null, notes: [] },
  open: null, // 開いているカードの id
  missing: new Set(), // 本文で見つからなかった疑問
  runs: {}, // 疑問 id → { page, data, note, reply }(走っている間。ページを移っても正しい所に書く)
}

// ---------- 開く ----------
const toUrl = (p) => (window.YOHAKU_BASE || "page://localhost") + p.split("/").map(encodeURIComponent).join("/")

async function openPath(input) {
  let p
  try { p = await invoke("resolve", { path: input }) } catch (e) { return toast(String(e)) }
  $("#page").style.display = "block"
  $("#welcome").style.display = "none"
  $("#page").src = toUrl(p)
}

async function onPageReady(path, title) {
  S.page = path
  S.title = title || path.split("/").pop()
  $("#addr").value = path
  $("#pageTitle").textContent = S.title
  document.title = `${S.title} — 余白問答`
  addRecent(path)
  S.data = await invoke("load_notes", { page: path })
  S.data.page = path
  S.data.title = S.title
  S.open = null
  render()
  sendNotes()
}

const RECENT = "yohaku.recent"
const recent = () => JSON.parse(localStorage.getItem(RECENT) || "[]")
function addRecent(p) {
  localStorage.setItem(RECENT, JSON.stringify([p, ...recent().filter((x) => x !== p)].slice(0, 12)))
  $("#recent").innerHTML = recent().map((x) => `<option value="${esc(x)}">`).join("")
}

// ---------- ページ(iframe)とのやりとり ----------
const toPage = (m) => $("#page").contentWindow?.postMessage({ yohaku: 1, ...m }, "*")
function sendNotes() {
  toPage({
    t: "notes",
    active: S.open,
    notes: S.data.notes.map((n) => ({ id: n.id, quote: n.quote, prefix: n.prefix, suffix: n.suffix, state: n.state, question: n.question })),
  })
}

addEventListener("message", (e) => {
  const d = e.data
  if (!d || !d.yohaku || e.source !== $("#page").contentWindow) return
  if (d.t === "ready") onPageReady(d.path, d.title)
  if (d.t === "new") {
    const n = {
      id: "q" + Date.now().toString(36),
      quote: d.quote, prefix: d.prefix, suffix: d.suffix, path: d.path || [],
      question: "", guess: "", state: "open", created: new Date().toISOString(),
      session: null, thread: [],
    }
    S.data.notes.push(n)
    S.open = n.id
    render()
    sendNotes()
    save()
    setTimeout(() => document.querySelector(`.card[data-id="${n.id}"] textarea.question`)?.focus(), 30)
  }
  if (d.t === "focus") { S.open = d.id; render(); scrollCard(d.id) }
  if (d.t === "placed") { S.missing = new Set(d.missing); markMissing() }
})

// ---------- 保存 ----------
let saveTimer = null
function save(page = S.page, data = S.data) {
  if (!page) return
  clearTimeout(saveTimer)
  saveTimer = setTimeout(async () => {
    try {
      const md = await invoke("save_notes", { page, data, md: toMarkdown(data) })
      if (page === S.page) $("#savedAt").textContent = "保存: " + md
    } catch (e) { toast("保存できない: " + e) }
  }, 250)
}

function toMarkdown(data) {
  const out = [`# 疑問：${data.title || ""}`, `ファイル：${data.page}`, ""]
  for (const n of data.notes) {
    out.push(`## ${n.path.length ? n.path.join(" > ") : "(見出しなし)"}  [${D.text.state[n.state]}]`)
    out.push(...n.quote.split("\n").map((l) => "> " + l))
    out.push(`疑問：${n.question || "(未記入)"}`)
    if (n.guess.trim()) out.push(`予想：${n.guess}`)
    for (const m of n.thread) {
      if (m.role === "claude") out.push("", "**Claude**:", "", m.text || "(答えなし)", "")
      else if (m.kind !== "first") out.push("", `**自分**: ${m.text}`)
    }
    out.push("")
  }
  return out.join("\n")
}

// ---------- 一覧の描画 ----------
function render() {
  const notes = S.data.notes
  const c = { open: 0, answered: 0, resolved: 0 }
  notes.forEach((n) => c[n.state]++)
  $("#count").textContent = notes.length ? `疑問 ${notes.length}(未回答 ${c.open}・回答あり ${c.answered}・解決 ${c.resolved})` : ""
  $("#list").innerHTML = notes.length ? notes.map(cardHtml).join("") : `<div class="empty">${D.text.empty}</div>`
  document.querySelectorAll(".msg.claude[data-md]").forEach(renderMd)
}

function cardHtml(n) {
  const st = D.text.state[n.state]
  const head = `<div class="head" data-act="toggle">
    <div class="path">${esc(n.path.join(" › ") || "—")}<span class="badge">${st}</span></div>
    <div class="q1">${n.question ? esc(n.question) : `<span class="ph">「${esc(n.quote.slice(0, 60))}」</span>`}</div></div>`
  if (S.open !== n.id) return `<div class="card ${n.state}" data-id="${n.id}">${head}</div>`
  const run = S.runs[n.id]
  const asked = n.thread.length > 0
  return `<div class="card ${n.state}" data-id="${n.id}">${head}<div class="body">
    <div class="missingNote" hidden>本文の中で見つからない(ページが変わった?)</div>
    <blockquote class="quote">${esc(n.quote)}</blockquote>
    <textarea class="question" rows="3" placeholder="${D.text.question}" ${asked ? "readonly" : ""}>${esc(n.question)}</textarea>
    ${asked && !n.guess.trim() ? "" : `<textarea class="guess" rows="2" placeholder="${D.text.guess}" ${asked ? "readonly" : ""}>${esc(n.guess)}</textarea>`}
    ${asked ? "" : `<div class="actions"><button class="primary" data-act="ask">Claude に聞く</button><span class="muted">⌘↩</span></div>`}
    <div class="thread">${n.thread.map((m, i) => msgHtml(n, m, i)).join("")}</div>
    ${asked ? `<textarea class="follow" rows="2" placeholder="${D.text.follow}" ${run ? "disabled" : ""}></textarea>
      <div class="actions"><button data-act="follow" ${run ? "disabled" : ""}>続けて聞く</button></div>` : ""}
    <div class="actions">
      ${run ? `<button data-act="cancel">止める</button>` : ""}
      <span class="grow"></span>
      <button class="small" data-act="state">${n.state === "resolved" ? "未解決に戻す" : "解決した ✓"}</button>
      <button class="small" data-act="del">削除</button>
    </div></div></div>`
}

function msgHtml(n, m, i) {
  if (m.role === "me") {
    if (m.kind === "first") return "" // 疑問と予想は上の欄に出ている
    return `<div class="msg me"><span class="lbl">自分</span>${esc(m.text)}</div>`
  }
  const tools = m.tools?.length ? `<div class="tools">${m.tools.map(esc).join(" · ")}</div>` : ""
  if (m.error) return `<div class="msg claude err">${tools}${esc(m.error)}</div>`
  return `<div class="msg claude" id="m-${n.id}-${i}" data-md="1">${tools}<div class="txt"></div></div>`
}

// 答えの Markdown と数式。marked に食われないよう、数式は先に預けて後で戻す
function mdToHtml(src) {
  const stash = []
  const keep = (m) => `\u0000${stash.push(m) - 1}\u0000`
  const s = src.replace(/\$\$[\s\S]+?\$\$/g, keep).replace(/\$[^$\n]+?\$/g, keep)
  const html = window.marked ? window.marked.parse(s) : esc(s).replace(/\n/g, "<br>")
  return html.replace(/\u0000(\d+)\u0000/g, (_, i) => esc(stash[i]))
}
function renderMd(el) {
  const [, id, i] = el.id.match(/^m-(.+)-(\d+)$/)
  const n = findNote(id)
  const m = n?.thread[+i]
  if (!m) return
  const txt = el.querySelector(".txt")
  txt.innerHTML = mdToHtml(m.text || "")
  if (m.pending) txt.classList.add("cursor")
  else window.renderMathInElement?.(txt, { delimiters: [{ left: "$$", right: "$$", display: true }, { left: "$", right: "$", display: false }], throwOnError: false })
  el.querySelector(".tools") && (el.querySelector(".tools").innerHTML = m.tools.map(esc).join(" · "))
}

const findNote = (id) => S.data.notes.find((n) => n.id === id) || S.runs[id]?.note
function scrollCard(id) {
  document.querySelector(`.card[data-id="${id}"]`)?.scrollIntoView({ block: "nearest", behavior: "smooth" })
}
function markMissing() {
  document.querySelectorAll(".card").forEach((c) => {
    const miss = S.missing.has(c.dataset.id)
    c.classList.toggle("missing", miss)
    const w = c.querySelector(".missingNote")
    if (w) w.hidden = !miss
  })
}

// ---------- 操作 ----------
$("#list").addEventListener("click", (e) => {
  const act = e.target.closest("[data-act]")?.dataset.act
  const card = e.target.closest(".card")
  if (!act || !card) return
  const n = findNote(card.dataset.id)
  if (act === "toggle") {
    S.open = S.open === n.id ? null : n.id
    render(); markMissing(); sendNotes()
    if (S.open) toPage({ t: "scrollTo", id: n.id })
  }
  if (act === "ask") askFirst(n)
  if (act === "follow") askFollow(n, card.querySelector("textarea.follow").value)
  if (act === "cancel") invoke("cancel", { id: n.id })
  if (act === "state") {
    n.state = n.state === "resolved" ? (n.thread.some((m) => m.role === "claude") ? "answered" : "open") : "resolved"
    render(); sendNotes(); save()
  }
  if (act === "del") {
    const b = e.target.closest("button")
    if (b.dataset.sure !== "1") { b.dataset.sure = "1"; b.textContent = "本当に消す"; return }
    S.data.notes = S.data.notes.filter((x) => x !== n)
    S.open = null
    render(); sendNotes(); save()
  }
})

$("#list").addEventListener("input", (e) => {
  const card = e.target.closest(".card")
  if (!card) return
  const n = findNote(card.dataset.id)
  if (e.target.classList.contains("question")) n.question = e.target.value
  if (e.target.classList.contains("guess")) n.guess = e.target.value
  if (e.target.classList.contains("question")) {
    const q1 = card.querySelector(".q1")
    q1.textContent = n.question || `「${n.quote.slice(0, 60)}」`
  }
  save()
})
$("#list").addEventListener("blur", (e) => { if (e.target.matches("textarea.question")) sendNotes() }, true)

$("#list").addEventListener("keydown", (e) => {
  if (!(e.key === "Enter" && (e.metaKey || e.ctrlKey))) return
  const card = e.target.closest(".card")
  if (!card) return
  e.preventDefault()
  const n = findNote(card.dataset.id)
  if (e.target.matches("textarea.follow")) askFollow(n, e.target.value)
  else if (!n.thread.length) askFirst(n)
})

function askFirst(n) {
  if (!n.question.trim()) {
    toast("先に疑問を書いてください")
    return document.querySelector(`.card[data-id="${n.id}"] textarea.question`)?.focus()
  }
  n.thread.push({ role: "me", kind: "first", text: n.question, at: new Date().toISOString() })
  startClaude(n, D.firstPrompt(n, S.page))
}
function askFollow(n, text) {
  if (!text.trim() || S.runs[n.id]) return
  n.thread.push({ role: "me", text, at: new Date().toISOString() })
  startClaude(n, text)
}

function startClaude(n, prompt) {
  const reply = { role: "claude", text: "", tools: [], pending: true, at: new Date().toISOString() }
  n.thread.push(reply)
  S.runs[n.id] = { page: S.page, data: S.data, note: n, reply }
  render(); markMissing(); save()
  invoke("ask", { id: n.id, page: S.page, prompt, system: D.system, model: D.model, session: n.session })
    .catch((e) => finish(n.id, String(e)))
}

// Rust から流れてくる答え
let paintQueued = new Set()
T.event.listen("claude", ({ payload: { id, kind, data } }) => {
  const r = S.runs[id]
  if (!r) return
  if (kind === "session") r.note.session = data
  if (kind === "delta") r.reply.text += data
  if (kind === "tool") { r.reply.tools.push(data); if (r.reply.text && !r.reply.text.endsWith("\n\n")) r.reply.text += "\n\n" }
  if (kind === "done") {
    if (!r.reply.text.trim()) r.reply.text = data.text || ""
    r.note.session = data.session || r.note.session
    return finish(id)
  }
  if (kind === "error") return finish(id, typeof data === "string" ? data : JSON.stringify(data))
  // 1コマに1回だけ描き直す(textarea は触らない)
  if (!paintQueued.has(id)) {
    paintQueued.add(id)
    requestAnimationFrame(() => {
      paintQueued.delete(id)
      const i = r.note.thread.indexOf(r.reply)
      const el = document.getElementById(`m-${id}-${i}`)
      if (el && r.page === S.page) renderMd(el)
    })
  }
})

function finish(id, error) {
  const r = S.runs[id]
  if (!r) return
  delete S.runs[id]
  r.reply.pending = false
  if (error) r.reply.error = error
  else if (r.note.state === "open") r.note.state = "answered"
  save(r.page, r.data)
  if (r.page === S.page) {
    render(); markMissing(); sendNotes()
    document.querySelector(`.card[data-id="${id}"] textarea.follow`)?.focus()
  }
}

// ---------- 上の帯・開き方 ----------
$("#addr").addEventListener("keydown", (e) => { if (e.key === "Enter") openPath($("#addr").value) })
$("#reloadBtn").addEventListener("click", () => { if (S.page) $("#page").src = toUrl(S.page) + "?t=" + Date.now() })
$("#openBtn").addEventListener("click", async () => {
  const p = await invoke("pick_file").catch((e) => toast(String(e)))
  if (p) openPath(p)
})
$("#copyBtn").addEventListener("click", async () => {
  if (!S.page) return
  await navigator.clipboard.writeText(toMarkdown(S.data))
  toast("Markdown をコピーした")
})

T.event.listen("tauri://drag-enter", () => document.body.classList.add("drag"))
T.event.listen("tauri://drag-leave", () => document.body.classList.remove("drag"))
T.event.listen("tauri://drag-drop", ({ payload }) => {
  document.body.classList.remove("drag")
  const p = payload.paths?.find((x) => /\.html?$/i.test(x))
  if (p) openPath(p)
  else toast("HTML ファイルを落としてください")
})

function toast(msg) {
  const t = $("#toast")
  t.textContent = msg
  t.classList.add("on")
  clearTimeout(toast.t)
  toast.t = setTimeout(() => t.classList.remove("on"), 2400)
}

async function welcome() {
  const sample = await invoke("sample_path")
  const items = [...recent()]
  let html = ""
  if (sample) html += `<h3>見本</h3><button data-p="${esc(sample)}">${esc(sample)}</button>`
  if (items.length) html += `<h3>最近ひらいた</h3>` + items.map((p) => `<button data-p="${esc(p)}">${esc(p)}</button>`).join("")
  $("#welcomeList").innerHTML = html
  $("#welcomeList").onclick = (e) => { const p = e.target.closest("button")?.dataset.p; if (p) openPath(p) }
}

// ---------- 起動 ----------
;(async () => {
  addRecent(recent()[0] || "")
  localStorage.setItem(RECENT, JSON.stringify(recent().filter(Boolean)))
  await welcome()
  const first = await invoke("initial_path")
  if (first) openPath(first)
  if (await invoke("is_develop")) {
    const s = document.createElement("script")
    s.src = "page://localhost/__devkit/dev.js"
    Object.assign(s.dataset, { app: "81", save: "page://localhost/__devkit/save", log: "page://localhost/__devkit/log/" })
    document.body.appendChild(s)
  }
})()
