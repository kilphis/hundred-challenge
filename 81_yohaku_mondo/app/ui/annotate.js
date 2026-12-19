// 開いたページ(iframe の中)に差し込まれる。page.rs が </body> の前に入れる。
// 役目: 文字を選ぶ → 「？ 疑問を書く」ボタン → 親(画面)へ知らせる / 親から来た疑問の一覧に印を付ける
// 親とは postMessage だけでやりとりする(親は tauri://、ここは page:// で別オリジンのため)
(() => {
  if (window.__yohaku) return
  window.__yohaku = true
  const post = (m) => parent.postMessage({ yohaku: 1, ...m }, "*")

  const css = document.createElement("style")
  css.textContent = `
    mark.yq{background:rgba(255,205,60,.42);color:inherit;border-bottom:2px solid #e0a800;cursor:pointer;border-radius:2px;padding:0}
    mark.yq.answered{background:rgba(90,160,255,.26);border-bottom-color:#3b82f6}
    mark.yq.resolved{background:rgba(80,200,120,.22);border-bottom-color:#22a35a}
    mark.yq.active{outline:2px solid #f97316;outline-offset:1px}
    #yq-btn{position:absolute;z-index:2147483647;font:600 13px/1 system-ui,sans-serif;background:#1f2937;color:#fff;
      border:none;border-radius:999px;padding:8px 13px;cursor:pointer;box-shadow:0 4px 14px rgba(0,0,0,.25);display:none}
    #yq-btn:hover{background:#f97316}`
  document.head.appendChild(css)

  // ---- 本文の文字を1本の文字列として扱う(印の位置はこの文字列の中の位置) ----
  const SKIP = new Set(["SCRIPT", "STYLE", "NOSCRIPT", "TEXTAREA", "MJX-CONTAINER", "BUTTON"])
  function textNodes() {
    const out = []
    const w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, {
      acceptNode(n) {
        for (let p = n.parentElement; p && p !== document.body; p = p.parentElement) {
          if (SKIP.has(p.tagName) || p.id === "yq-btn") return NodeFilter.FILTER_REJECT
        }
        return NodeFilter.FILTER_ACCEPT
      },
    })
    while (w.nextNode()) out.push(w.currentNode)
    return out
  }
  function flat() {
    const nodes = textNodes()
    const starts = []
    let s = ""
    for (const n of nodes) { starts.push(s.length); s += n.data }
    return { s, nodes, starts }
  }
  // 選択の端(node, offset) → 1本の文字列の中の位置
  function offsetOf(F, node, off) {
    if (node.nodeType === Node.TEXT_NODE) {
      const i = F.nodes.indexOf(node)
      if (i >= 0) return F.starts[i] + off
    }
    // 要素のときは、その位置より後ろにある最初の文字
    const ref = node.nodeType === Node.TEXT_NODE ? node : (node.childNodes[off] || node)
    for (let i = 0; i < F.nodes.length; i++) {
      const pos = ref.compareDocumentPosition(F.nodes[i])
      if (F.nodes[i] === ref || pos & Node.DOCUMENT_POSITION_FOLLOWING || pos & Node.DOCUMENT_POSITION_CONTAINED_BY) return F.starts[i]
    }
    return F.s.length
  }

  // 選んだ所の見出しの道筋(h1 > h2 > h3 > h4)
  function headingPath(node) {
    const el = node.nodeType === Node.TEXT_NODE ? node.parentElement : node
    const stack = []
    for (const h of document.querySelectorAll("h1,h2,h3,h4")) {
      if (h === el || h.contains(el)) break
      if (!(h.compareDocumentPosition(el) & Node.DOCUMENT_POSITION_FOLLOWING)) break
      const lv = +h.tagName[1]
      while (stack.length && stack[stack.length - 1].lv >= lv) stack.pop()
      stack.push({ lv, t: h.textContent.trim().replace(/\s+/g, " ").slice(0, 60) })
    }
    return stack.map((x) => x.t)
  }

  // ---- 選択 → ボタン ----
  const btn = document.createElement("button")
  btn.id = "yq-btn"
  btn.textContent = "？ 疑問を書く"
  document.body.appendChild(btn)
  let pending = null

  document.addEventListener("mouseup", (e) => {
    if (e.target === btn) return
    setTimeout(() => {
      const sel = getSelection()
      if (!sel.rangeCount || sel.isCollapsed || !sel.toString().trim()) { btn.style.display = "none"; return }
      const r = sel.getRangeAt(0)
      const F = flat()
      let a = offsetOf(F, r.startContainer, r.startOffset)
      let b = offsetOf(F, r.endContainer, r.endOffset)
      while (a < b && /\s/.test(F.s[a])) a++
      while (b > a && /\s/.test(F.s[b - 1])) b--
      if (b <= a) { btn.style.display = "none"; return }
      pending = {
        quote: F.s.slice(a, b),
        prefix: F.s.slice(Math.max(0, a - 40), a),
        suffix: F.s.slice(b, b + 40),
        path: headingPath(r.startContainer),
      }
      const rect = r.getBoundingClientRect()
      btn.style.left = `${Math.min(rect.right, innerWidth - 140) + scrollX}px`
      btn.style.top = `${rect.bottom + scrollY + 6}px`
      btn.style.display = "block"
    }, 0)
  })
  btn.addEventListener("mousedown", (e) => e.preventDefault()) // 選択を消さない
  btn.addEventListener("click", () => {
    if (!pending) return
    post({ t: "new", ...pending })
    pending = null
    btn.style.display = "none"
    getSelection().removeAllRanges()
  })

  // ---- 印を付ける ----
  function clearMarks() {
    for (const m of document.querySelectorAll("mark.yq")) {
      const p = m.parentNode
      while (m.firstChild) p.insertBefore(m.firstChild, m)
      p.removeChild(m)
      p.normalize()
    }
  }
  // 前後の文字が一番よく合う出現を選ぶ
  function locate(s, n) {
    let best = -1, bestScore = -1
    for (let i = s.indexOf(n.quote); i >= 0; i = s.indexOf(n.quote, i + 1)) {
      let sc = 0
      const pre = n.prefix || "", suf = n.suffix || ""
      for (let k = 1; k <= pre.length && s[i - k] === pre[pre.length - k]; k++) sc++
      const e = i + n.quote.length
      for (let k = 0; k < suf.length && s[e + k] === suf[k]; k++) sc++
      if (sc > bestScore) { best = i; bestScore = sc }
    }
    return best
  }
  function wrap(F, a, b, n) {
    let first = null
    for (let i = 0; i < F.nodes.length; i++) {
      const ns = F.starts[i], node = F.nodes[i], ne = ns + node.data.length
      if (ne <= a || ns >= b) continue
      const x = Math.max(a, ns) - ns, y = Math.min(b, ne) - ns
      if (!node.data.slice(x, y).trim()) continue
      let t = node
      if (x > 0) t = t.splitText(x)
      if (y - x < t.data.length) t.splitText(y - x)
      const m = document.createElement("mark")
      m.className = `yq ${n.state || ""}`
      m.dataset.id = n.id
      m.title = n.question || "(疑問はまだ空)"
      t.parentNode.insertBefore(m, t)
      m.appendChild(t)
      first ??= m
    }
    return first
  }
  let notes = []
  function apply(list, active) {
    notes = list
    clearMarks()
    const missing = []
    for (const n of notes) {
      const F = flat() // 印を付けるたびに文字の節が割れるので取り直す
      const i = locate(F.s, n)
      if (i < 0) { missing.push(n.id); continue }
      const m = wrap(F, i, i + n.quote.length, n)
      if (m && n.id === active) m.classList.add("active")
    }
    post({ t: "placed", missing })
  }
  document.addEventListener("click", (e) => {
    const m = e.target.closest?.("mark.yq")
    if (m) post({ t: "focus", id: m.dataset.id })
  })

  addEventListener("message", (e) => {
    const d = e.data
    if (!d || !d.yohaku) return
    if (d.t === "notes") apply(d.notes, d.active)
    if (d.t === "scrollTo") {
      for (const m of document.querySelectorAll("mark.yq.active")) m.classList.remove("active")
      const ms = document.querySelectorAll(`mark.yq[data-id="${d.id}"]`)
      ms.forEach((m) => m.classList.add("active"))
      ms[0]?.scrollIntoView({ block: "center", behavior: "smooth" })
    }
  })

  // 数式の描画(MathJax)が済んでから知らせる。描画で本文の節が変わるため
  const ready = async () => {
    try { if (window.MathJax?.startup?.promise) await window.MathJax.startup.promise } catch {}
    post({ t: "ready", path: decodeURIComponent(location.pathname), title: document.title })
  }
  if (document.readyState === "complete") ready()
  else addEventListener("load", ready)
})()
