// _devkit/dev.js — ブラウザアプリの開発モード(100日チャレンジ共通、day62 で作成)
//
// 何をするか
//   1. 操作を「何フレーム目か」付きで全部記録する(間引かない)。ページをまたいでも続く(sessionStorage)
//   2. Math.random を種つきに差し替える(種は記録に残す → 再生で同じ乱数)
//   3. メモ欄(画面の右)。書いたメモにもフレーム番号が付く → 再生でその瞬間を撮れる
//   4. 保存: 「保存」ボタン・ページを離れるとき に data-save へ POST(JSON)
//   5. 再生: URL に ?replay=<記録の id> を付けて開くと、同じフレームで同じ操作を流す
//
// 使い方(読み込む側)
//   <script src="/devkit/dev.js" data-app="62" data-save="/devkit/save" data-log="/devkit/log/"
//           data-ready="phx" data-memo="right"></script>
//   data-ready="phx" … LiveView の接続(phx:page-loading-stop)を 0 フレーム目にする。無ければ load
//   data-memo="pause" … ゲーム用。メモ欄を最初は隠し、window.__devkit.showMemo(true/false) で出し入れ
//
// 外から見えるもの: window.__devkit = { mode, seg, frame, notes, done, showMemo }
//   capture.py はこれを見て、メモの瞬間に撮る・再生の終わりを待つ
//
// 再現が崩れるもの: サーバー側の乱数(day62 のガチャ)、Web Worker、音の再生時刻、
//   requestAnimationFrame の時刻(まだ差し替えていない。時刻で動くゲームは近い場面になるだけ)
(() => {
  if (window.__devkit) return
  const me = document.currentScript
  const cfg = {
    app: me?.dataset.app || location.pathname,
    save: me?.dataset.save || "/devkit/save",
    log: me?.dataset.log || "/devkit/log/",
    ready: me?.dataset.ready || "load",
    memo: me?.dataset.memo || "right",
  }
  const KEY = "devkit:session"
  const params = new URLSearchParams(location.search)
  const replayId = params.get("replay")

  // ---------- 記録の状態(ページをまたいで持つ) ----------
  const stamp = () => {
    const d = new Date(), p = (n) => String(n).padStart(2, "0")
    return `${d.getFullYear()}${p(d.getMonth() + 1)}${p(d.getDate())}_${p(d.getHours())}${p(d.getMinutes())}${p(d.getSeconds())}`
  }
  let S = JSON.parse(sessionStorage.getItem(KEY) || "null")
  if (replayId && S?.replayOf !== replayId) S = null // 新しく再生を始める
  if (!replayId && S?.mode === "replay" && S.done) S = null // 再生が終わったあと普通に開いたら記録に戻る
  if (!S) {
    S = {
      id: stamp(), app: cfg.app, mode: replayId ? "replay" : "record",
      replayOf: replayId || null, seed: (Math.random() * 2 ** 32) >>> 0,
      userAgent: navigator.userAgent, pages: [], notes: [], done: false,
    }
  }
  const segIndex = S.pages.length
  const seg = { url: location.pathname + location.search, startedAt: new Date().toISOString(), frames: 0, w: innerWidth, h: innerHeight, events: [] }
  S.pages.push(seg)
  const persist = () => { try { sessionStorage.setItem(KEY, JSON.stringify(S)) } catch (e) { console.warn("[devkit] 保存しきれない", e) } }

  // ---------- 乱数を種つきにする(ページごとに seed + ページ番号) ----------
  const mulberry32 = (a) => () => {
    a |= 0; a = (a + 0x6d2b79f5) | 0
    let t = Math.imul(a ^ (a >>> 15), 1 | a)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
  let seedFor = (s) => { Math.random = mulberry32(s + segIndex) }
  seedFor(S.seed)

  // ---------- フレームを数える ----------
  let frame = 0, started = false
  const tick = () => { if (started) { frame++; seg.frames = frame; api.frame = frame; onFrame() } requestAnimationFrame(tick) }
  requestAnimationFrame(tick)
  const start = () => { if (started) return; started = true; api.frame = 0; onStart() }
  const waitReady = () => {
    if (cfg.ready === "phx" && document.querySelector("[data-phx-main]")) {
      window.addEventListener("phx:page-loading-stop", () => setTimeout(start, 0), { once: true })
    } else if (document.readyState === "complete") start()
    else window.addEventListener("load", start, { once: true })
  }

  // ---------- 要素を後で見つけられる形にする ----------
  const selectorOf = (el) => {
    if (!(el instanceof Element)) return null
    const parts = []
    while (el && el.nodeType === 1 && el !== document.documentElement) {
      if (el.id) { parts.unshift("#" + CSS.escape(el.id)); break }
      let i = 1, s = el
      while ((s = s.previousElementSibling)) if (s.tagName === el.tagName) i++
      parts.unshift(`${el.tagName.toLowerCase()}:nth-of-type(${i})`)
      el = el.parentElement
    }
    return parts.join(">")
  }
  const inPanel = (el) => el instanceof Node && panel?.contains(el)

  // ---------- 記録 ----------
  const TYPES = ["pointerdown", "pointermove", "pointerup", "click", "keydown", "keyup", "input", "change", "wheel", "submit"]
  const record = (e) => {
    if (S.mode !== "record" || !e.isTrusted || inPanel(e.target)) return
    const ev = { f: started ? frame : 0, t: e.type, sel: selectorOf(e.target) }
    if ("clientX" in e) Object.assign(ev, { x: e.clientX, y: e.clientY, b: e.button, bs: e.buttons })
    if (e.type.startsWith("key")) Object.assign(ev, { key: e.key, code: e.code, mod: [e.shiftKey, e.ctrlKey, e.altKey, e.metaKey].map(Number).join("") })
    if (e.type === "wheel") Object.assign(ev, { dx: e.deltaX, dy: e.deltaY })
    if (e.type === "submit") {
      ev.sub = selectorOf(e.submitter)
      // 送った中身をそのまま残す(ブラウザの自動入力は input が記録されないので、ここでしか分からない)
      const form = e.target instanceof HTMLFormElement ? e.target : null
      if (form) ev.fields = Object.fromEntries([...form.elements]
        .filter((x) => x.name && "value" in x && x.type !== "hidden" && x.type !== "submit")
        .map((x) => [x.name, x.type === "checkbox" ? x.checked : x.value]))
    }
    if ((e.type === "input" || e.type === "change") && "value" in e.target) ev.v = e.target.type === "checkbox" ? e.target.checked : e.target.value
    seg.events.push(ev)
  }
  for (const t of TYPES) window.addEventListener(t, record, { capture: true, passive: true })

  // ---------- 再生 ----------
  let queue = []
  const find = (ev) => (ev.sel && document.querySelector(ev.sel)) || (ev.x != null && document.elementFromPoint(ev.x, ev.y)) || document.body
  const fire = (ev) => {
    const el = find(ev)
    const base = { bubbles: true, cancelable: true, composed: true }
    const mouse = { ...base, clientX: ev.x, clientY: ev.y, button: ev.b, buttons: ev.bs }
    switch (ev.t) {
      case "pointerdown": case "pointermove": case "pointerup":
        el.dispatchEvent(new PointerEvent(ev.t, { ...mouse, pointerId: 1, pointerType: "mouse", isPrimary: true })); break
      case "click":
        // 送信ボタンの click は流さない(下の submit で送る。Enter で送った場合も同じ道になる)
        if (el.closest?.("form") && el.matches?.("button:not([type]),button[type=submit],input[type=submit]")) break
        if (el.click) el.click(); else el.dispatchEvent(new MouseEvent("click", mouse)); break
      case "keydown": case "keyup": {
        const [s, c, a, m] = (ev.mod || "0000").split("").map((d) => d === "1")
        el.dispatchEvent(new KeyboardEvent(ev.t, { ...base, key: ev.key, code: ev.code, shiftKey: s, ctrlKey: c, altKey: a, metaKey: m })); break
      }
      case "input": case "change":
        if (el.type === "checkbox") el.checked = ev.v; else if ("value" in el) el.value = ev.v
        el.dispatchEvent(new Event(ev.t, base)); break
      case "wheel": el.dispatchEvent(new WheelEvent("wheel", { ...mouse, deltaX: ev.dx, deltaY: ev.dy })); break
      case "submit": {
        const form = el.closest?.("form") || el
        // 記録した送信時の中身を入れ直す(自動入力の分もここで再現される)
        for (const [name, v] of Object.entries(ev.fields || {})) {
          const x = form.elements?.namedItem(name)
          if (!x || !("value" in x)) continue
          if (x.type === "checkbox") x.checked = v; else x.value = v
        }
        const sub = ev.sub && document.querySelector(ev.sub)
        if (form.requestSubmit) form.requestSubmit(sub && sub.form === form ? sub : undefined)
        break
      }
    }
  }
  const onFrame = () => {
    while (queue.length && queue[0].f <= frame) fire(queue.shift())
    if (S.mode === "replay" && !S.done && started && queue.length === 0) {
      // 記録のこのページの長さまで待ってから「終わり」(最後のページなら全体の終わり)
      const rec = S.replayLog?.pages[segIndex]
      if (!rec || frame >= rec.frames) {
        if (segIndex >= (S.replayLog?.pages.length || 0) - 1) { S.done = true; api.done = true; persist(); status() }
      }
    }
    if (frame % 15 === 0) status()
  }
  const onStart = async () => {
    if (S.mode === "replay") {
      if (!S.replayLog) {
        const r = await fetch(cfg.log + encodeURIComponent(S.replayOf))
        if (!r.ok) { status(`記録 ${S.replayOf} が読めない`); return }
        S.replayLog = await r.json()
        S.seed = S.replayLog.seed
        seedFor(S.seed)
        S.notes = S.replayLog.notes || []
        persist()
      }
      queue = [...(S.replayLog.pages[segIndex]?.events || [])]
    }
    renderNotes(); status()
  }

  // ---------- 保存 ----------
  const payload = () => {
    const { replayLog, ...rest } = S
    return JSON.stringify({ ...rest, savedAt: new Date().toISOString() })
  }
  const save = async () => {
    if (S.mode !== "record") return
    persist()
    try {
      const r = await fetch(cfg.save, { method: "POST", headers: { "content-type": "application/json" }, body: payload(), keepalive: true })
      const j = await r.json()
      status(`保存した: ${j.file || S.id}`)
    } catch (e) { status("保存に失敗") }
  }
  addEventListener("pagehide", () => {
    persist()
    if (S.mode === "record") navigator.sendBeacon(cfg.save, new Blob([payload()], { type: "application/json" }))
  })

  // ---------- メモ欄 ----------
  let panel, statusEl, notesEl, area
  const buildPanel = () => {
    const css = document.createElement("style")
    css.textContent = `
      #devkit{position:fixed;top:0;right:0;width:280px;height:100vh;z-index:2147483647;display:flex;flex-direction:column;gap:6px;
        padding:8px;background:rgba(20,20,24,.94);color:#e8e8ee;font:12px/1.5 ui-monospace,Menlo,monospace;box-shadow:-2px 0 10px rgba(0,0,0,.4)}
      #devkit.closed{width:auto;height:auto;padding:4px 8px}
      #devkit.closed > :not(.dk-head){display:none}
      #devkit .dk-head{display:flex;justify-content:space-between;align-items:center;gap:8px}
      #devkit textarea{flex:0 0 90px;resize:vertical;background:#0d0d10;color:#fff;border:1px solid #444;border-radius:4px;padding:6px;font:inherit}
      #devkit button{background:#2d2d36;color:#fff;border:1px solid #555;border-radius:4px;padding:2px 8px;cursor:pointer;font:inherit}
      #devkit button:hover{background:#3d3d4a}
      #devkit .dk-notes{flex:1;overflow:auto;display:flex;flex-direction:column;gap:4px}
      #devkit .dk-note{background:#1c1c22;border-left:3px solid #e0b040;padding:3px 6px;white-space:pre-wrap}
      #devkit .dk-note.hit{border-left-color:#40d080}
      #devkit .dk-note small{color:#999}
      #devkit .dk-status{color:#aaa}
      html.devkit-open body{margin-right:280px}`
    document.head.append(css)
    panel = document.createElement("aside")
    panel.id = "devkit"
    panel.innerHTML = `
      <div class="dk-head"><b>DEV ${S.mode === "record" ? "● 記録中" : "▶ 再生中"}</b>
        <span><button data-act="save" title="記録を保存">保存</button> <button data-act="fold" title="たたむ">—</button></span></div>
      <div class="dk-status"></div>
      <textarea placeholder="気づいたことを書く(⌘/Ctrl+Enter で追加)。いまのフレーム番号が付く"></textarea>
      <button data-act="add">メモを追加</button>
      <div class="dk-notes"></div>`
    statusEl = panel.querySelector(".dk-status")
    notesEl = panel.querySelector(".dk-notes")
    area = panel.querySelector("textarea")
    panel.addEventListener("click", (e) => {
      const act = e.target.dataset?.act
      if (act === "save") save()
      if (act === "fold") { panel.classList.toggle("closed"); layout() }
      if (act === "add") addNote()
    })
    area.addEventListener("keydown", (e) => {
      e.stopPropagation()
      if (e.key === "Enter" && (e.metaKey || e.ctrlKey)) { e.preventDefault(); addNote() }
    })
    if (cfg.memo === "pause") panel.style.display = "none"
    document.body.append(panel)
    layout()
  }
  // メモ欄が開いているあいだは、アプリの画面を左に寄せて重ならないようにする(ゲーム用の pause は重ねる)
  const layout = () => {
    const open = cfg.memo === "right" && panel.style.display !== "none" && !panel.classList.contains("closed")
    document.documentElement.classList.toggle("devkit-open", open)
  }
  const addNote = () => {
    const text = area.value.trim()
    if (!text) return
    S.notes.push({ seg: segIndex, f: frame, url: seg.url, text, at: new Date().toISOString() })
    area.value = ""
    persist(); renderNotes(); save()
  }
  const renderNotes = () => {
    if (!notesEl) return
    notesEl.innerHTML = ""
    S.notes.forEach((n) => {
      const d = document.createElement("div")
      d.className = "dk-note" + (n.seg < segIndex || (n.seg === segIndex && n.f <= frame) ? " hit" : "")
      const s = document.createElement("small")
      s.textContent = `p${n.seg} f${n.f} ${n.url}\n`
      d.append(s, document.createTextNode(n.text))
      notesEl.append(d)
    })
  }
  const status = (msg) => {
    if (!statusEl) return
    if (msg) statusEl.dataset.msg = msg
    statusEl.textContent = `${S.id} ページ${segIndex} フレーム${frame}` + (S.done ? " 再生おわり" : "") + (statusEl.dataset.msg ? `\n${statusEl.dataset.msg}` : "")
    if (S.mode === "replay") renderNotes()
  }

  // ---------- 外から見えるもの ----------
  const api = (window.__devkit = {
    mode: S.mode, seg: segIndex, frame: 0, get notes() { return S.notes }, done: S.done, id: S.id,
    showMemo: (on) => { if (panel) { panel.style.display = on ? "" : "none"; layout() } },
    save,
    reset: () => { sessionStorage.removeItem(KEY); location.href = location.pathname },
  })

  const boot = () => { buildPanel(); waitReady(); persist() }
  if (document.body) boot(); else addEventListener("DOMContentLoaded", boot, { once: true })
})()
