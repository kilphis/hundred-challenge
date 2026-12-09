// Csound 楽器図鑑 — 画面と Csound のやりとり
//   楽器の中身は orc/*.orc、一覧とつまみは defs.js
import { Csound } from "./vendor/csound.js"
import { CATEGORIES, ORC_FILES, SOUNDFONT, BEAT, PHRASE_MELODY, PHRASE_RHYTHM, PHRASE_DRUMS, KEYMAP, DRUM_NAMES } from "./defs.js"

const $ = (s) => document.querySelector(s)
const HUES = [32, 8, 200, 280, 150, 330, 55]       // 種類ごとの色相
const ALL = CATEGORIES.flatMap((c, ci) => c.items.map((it) => ({ ...it, cat: c.name, hue: HUES[ci % HUES.length] })))
const SPAN = 29                                     // 鍵盤の数(半音)

let cs = null              // Csound のオブジェクト
let cur = ALL[0]           // 選んでいる楽器
let octave = 4             // 鍵盤のいちばん左のド = C4(MIDI 60)
let vel = 0.8
const held = new Map()     // 押している鍵(半音) → 止めるときの instr 番号("20.060" など)
const values = {}          // 楽器ごとのつまみの値(切り替えても覚えておく)
const code = {}            // instr 番号 → その楽器の Csound のコード
const udo = {}             // 自作の命令(opcode … endop)の名前 → コード
let orc = ""
let layout = null          // 物理キー → いまのキー配列での文字(Chrome のみ)

// ---------- Csound ----------
async function loadOrc() {
  const texts = await Promise.all(ORC_FILES.map((f) => fetch(`orc/${f}.orc`).then((r) => r.text())))
  orc = texts.join("\n")
  for (const m of orc.matchAll(/^instr (\d+)[^\n]*\n[\s\S]*?^endin/gm)) code[m[1]] = m[0]
  for (const m of orc.matchAll(/^opcode (\w+)[^\n]*\n[\s\S]*?^endop/gm)) udo[m[1]] = m[0]
}

// instr のコードに、その中で使っている自作の命令(UDO)の中身を付け足す(出口の Out・Out2 は省く)
function codeWithHelpers(id) {
  const c = code[id] || ""
  const used = Object.keys(udo).filter((n) => !/^Out2?$/.test(n) && new RegExp(`\\b${n}\\b`).test(c))
  return [c, ...used.map((n) => udo[n])].join("\n\n")
}

async function boot() {
  $("#start").disabled = true
  $("#start").textContent = "読み込み中…"
  cs = await Csound()
  // 録音の音源(4MB)を、Csound の中の仮想ファイルに書き込む。orc の sfload がこの名前で読む
  $("#start").textContent = "録音の音源を読み込み中…"
  // 音源が無いと sfload で orc 全体が通らず、組み込みの楽器まで鳴らなくなる。無ければ録音の楽器だけ外す
  const res = await fetch(`samples/${SOUNDFONT}`)
  if (res.ok) await cs.fs.writeFile(SOUNDFONT, new Uint8Array(await res.arrayBuffer()))
  else { orc = orc.split("\n").filter((l) => !/sfload|sfpreset/.test(l)).join("\n").replace(/^instr 1[12]\d\b[\s\S]*?^endin/gm, ""); console.warn("音源が無いので録音の楽器を外した") }
  await cs.setOption("-odac")
  await cs.setOption("-d")
  await cs.setOption("-m0")
  const r = await cs.compileOrc(orc)
  if (r !== 0) { $("#status").textContent = "Csound のコードにエラー(コンソールを見る)"; return }
  await cs.start()
  window.__cs = cs           // 確かめ用(tools/smoke.py が音の大きさを測る)
  $("#boot").remove()
  $("#status").textContent = "Csound 7.0 (WebAssembly) で動作中"
  await cs.setControlChannel("rev", Number($("#rev").value))
  await sendKnobs()
}

const send = (line) => cs && cs.inputMessage(line)

async function sendKnobs() {
  if (!cs) return
  const v = values[cur.id]
  for (let i = 0; i < v.length; i++) await cs.setControlChannel(`${cur.id}_p${i + 1}`, v[i])
}

// ---------- 音を出す ----------
const hz = (midi) => 440 * 2 ** ((midi - 69) / 12)
const midiOf = (semi) => 12 * (octave + 1) + semi

function noteOn(semi) {
  if (!cs || held.has(semi)) return
  const midi = midiOf(semi)
  if (cur.hold) {
    // 押している間だけ鳴らす: p3 = -1(止めるまで鳴る)。小数の instr 番号で1音ずつ見分ける
    const tag = `${cur.id}.${String(midi).padStart(3, "0")}`
    send(`i ${tag} 0 -1 ${hz(midi).toFixed(3)} ${vel}`)
    held.set(semi, tag)
  } else {
    send(`i ${cur.id} 0 ${cur.dur} ${hz(midi).toFixed(3)} ${vel}`)
    held.set(semi, null)
  }
  keyEl(semi)?.classList.add("down")
}

function noteOff(semi) {
  if (!held.has(semi)) return
  const tag = held.get(semi)
  if (tag) send(`i -${tag} 0 0`)             // マイナスの番号 = その音を止める
  held.delete(semi)
  keyEl(semi)?.classList.remove("down")
}

const releaseAll = () => [...held.keys()].forEach(noteOff)

function playPhrase() {
  if (!cs) return
  const kind = cur.phrase ?? (cur.id >= 70 && cur.id < 80 ? "rhythm" : "melody")
  const notes = { rhythm: PHRASE_RHYTHM, drums: PHRASE_DRUMS, melody: PHRASE_MELODY }[kind]
  for (const [beat, len, note] of notes) {
    // ドラムは音番号ごとに打楽器が決まっているのでそのまま。ほかは C4 からの相対で、いまのオクターブへ
    const semi = kind === "drums" ? note - midiOf(0) : note - 60
    const midi = midiOf(semi)
    const dur = cur.hold ? len * BEAT * 0.95 : cur.dur
    send(`i ${cur.id} ${(beat * BEAT).toFixed(3)} ${dur.toFixed(3)} ${hz(midi).toFixed(3)} ${vel}`)
    // 鳴っている鍵を光らせる(見た目だけ)
    setTimeout(() => keyEl(semi)?.classList.add("down"), beat * BEAT * 1000)
    setTimeout(() => held.has(semi) || keyEl(semi)?.classList.remove("down"), (beat + len) * BEAT * 1000 - 30)
  }
}

// ---------- 画面 ----------
function buildList() {
  let html = ""
  CATEGORIES.forEach((c) => {
    html += `<h2>${c.name}</h2>`
    for (const it of c.items) html += `<button data-id="${it.id}"><span>${it.ja}</span><code>${it.op}</code></button>`
  })
  $("#list").innerHTML = html
  $("#list").addEventListener("click", (e) => {
    const b = e.target.closest("button[data-id]")
    if (b) select(Number(b.dataset.id))
  })
}

async function select(id) {
  releaseAll()
  const prev = cur
  cur = ALL.find((it) => it.id === id)
  values[id] ??= cur.knobs.map((k) => k[3])
  // 楽器に合うオクターブへ(ベース・ドラムは低く)。決まりの無い楽器へ戻ったら 4 に
  if (cur.oct) octave = cur.oct
  else if (prev !== cur && prev.oct) octave = 4
  $("#octv").textContent = octave
  document.body.style.setProperty("--hue", cur.hue)
  for (const b of $("#list").querySelectorAll("button")) b.classList.toggle("on", Number(b.dataset.id) === id)
  $("#list").querySelector(`[data-id="${id}"]`)?.scrollIntoView({ block: "nearest" })
  renderMain()
  await sendKnobs()
}

// つまみが「k-rate(鳴っている間も読み続ける)」か「i-rate(音の始まりに1回だけ読む)」かをコードから調べる
const rateOf = (i) => (new RegExp(`chnget "${cur.id}_p${i + 1}"`).test(code[cur.id]) ? "k" : "i")

function renderMain() {
  const it = cur
  const v = values[it.id]
  const tags = [it.cat, it.hold ? "鍵盤を押している間だけ鳴る" : `叩くと ${it.dur} 秒鳴る`]
  const knobs = it.knobs.map((k, i) => {
    const live = rateOf(i) === "k"
    return `<div class="knob"><div class="top"><span>${k[0]}<span class="rate ${live ? "live" : ""}">${live ? "鳴っている音も変わる" : "次の音から"}</span></span><output id="o${i}">${fmt(v[i], k[4])}</output></div>
      <input type="range" data-i="${i}" min="${k[1]}" max="${k[2]}" step="${k[4]}" value="${v[i]}"></div>`
  }).join("")
  $("#main").innerHTML = `
    <div class="title"><h2>${it.ja}</h2><code>${it.op}</code></div>
    <div class="tags">${tags.map((t) => `<span class="tag">${t}</span>`).join("")}${it.tbl ? `<span class="tag warn">本来は録音した波形ファイルを読む命令。ここでは計算で作った近い波形で代用</span>` : ""}${it.rec ? `<span class="tag warn">録音の再生(Csound 同梱の GM 音源)。Csound は音を計算しない</span>` : ""}</div>
    <p class="desc">${descOf(it.id)}</p>
    <div class="row">
      <div class="card"><h3>つまみ</h3>${knobs}
        <div class="btns"><button class="btn" id="phrase">見本を鳴らす <kbd>Space</kbd></button><button class="btn ghost" id="reset">つまみを初期値に</button></div>
      </div>
      <div class="card"><h3>この楽器の Csound のコード (orc/)</h3><pre class="code">${highlight(codeWithHelpers(it.id), it.op)}</pre></div>
    </div>
    <div class="card kbwrap"><h3>鍵盤</h3><div id="kb"></div>
      <div class="hint">PC のキーで弾ける: 下の段 <kbd>Z</kbd>〜<kbd>/</kbd> と 上の段 <kbd>Q</kbd>〜<kbd>P</kbd>(場所で決まるので、どのキー配列でも同じ位置)。
        <kbd>←</kbd><kbd>→</kbd> オクターブ、<kbd>↑</kbd><kbd>↓</kbd> 楽器を切り替え、<kbd>Space</kbd> 見本</div></div>`
  $("#main").querySelectorAll("input[type=range]").forEach((el) => el.addEventListener("input", onKnob))
  $("#phrase").onclick = playPhrase
  $("#reset").onclick = async () => { values[it.id] = it.knobs.map((k) => k[3]); renderMain(); await sendKnobs() }
  buildKeyboard()
}

async function onKnob(e) {
  const i = Number(e.target.dataset.i)
  const v = Number(e.target.value)
  values[cur.id][i] = v
  $(`#o${i}`).textContent = fmt(v, cur.knobs[i][4])
  if (cs) await cs.setControlChannel(`${cur.id}_p${i + 1}`, v)
}

const fmt = (v, step) => v.toFixed(Math.max(0, -Math.floor(Math.log10(step))))

// instr の上のコメント1行目を説明に使う("; " の後ろ)
const descOf = (id) => (code[id] || "").split("\n")[0].replace(/^instr \d+\s*;\s*/, "").replace(/^\w+(\s*の[^:]+)?:\s*/, "")

function highlight(src, op) {
  const esc = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;")
  return src.split("\n").map((line) => {
    const k = line.indexOf(";")
    let body = esc(k < 0 ? line : line.slice(0, k))
    const cm = k < 0 ? "" : `<span class="c">${esc(line.slice(k))}</span>`
    body = body.replace(/\b(instr|endin)\b/g, '<span class="kw">$1</span>')
      .replace(new RegExp(`\\b(${op})\\b`), '<span class="op">$1</span>')
      .replace(/(chnget(?::i)?)/g, '<span class="ch">$1</span>')
    return body + cm
  }).join("\n")
}

// ---------- 鍵盤 ----------
const CODE_OF = Object.fromEntries(Object.entries(KEYMAP).map(([c, s]) => [s, c]))
const isBlack = (s) => [1, 3, 6, 8, 10].includes(s % 12)
const keyEl = (semi) => document.querySelector(`#kb [data-s="${semi}"]`)

function keyLabel(semi) {
  const c = CODE_OF[semi]
  if (!c) return ""
  const ch = layout?.get(c) ?? c.replace(/^Key|^Digit/, "").replace("Comma", ",").replace("Period", ".").replace("Semicolon", ";").replace("Slash", "/")
  return ch.toUpperCase()
}

function buildKeyboard() {
  const kb = $("#kb")
  const whites = [...Array(SPAN).keys()].filter((s) => !isBlack(s))
  const W = 100 / whites.length
  let html = ""
  for (let s = 0; s < SPAN; s++) {
    const wi = whites.filter((w) => w < s).length
    const lab = keyLabel(s)
    const c = s % 12 === 0 ? `<span class="c4">C${octave + s / 12}</span>` : ""
    const drum = cur.drums && DRUM_NAMES[midiOf(s)]          // ドラムキットは鍵盤ごとの打楽器名
    const dn = drum ? `<span class="dn">${drum}</span>` : ""
    html += isBlack(s)
      ? `<div class="key b" data-s="${s}" style="left:${(wi - 0.32) * W}%;width:${W * 0.64}%">${dn}${lab}</div>`
      : `<div class="key w" data-s="${s}" style="left:${wi * W}%;width:${W}%">${c}${dn}${lab}</div>`
  }
  kb.innerHTML = html
  for (const s of held.keys()) keyEl(s)?.classList.add("down")
}

let mouseKey = null
$("#main").addEventListener("pointerdown", (e) => {
  const k = e.target.closest(".key")
  if (!k) return
  mouseKey = Number(k.dataset.s)
  noteOn(mouseKey)
})
$("#main").addEventListener("pointerover", (e) => {
  const k = e.target.closest(".key")
  if (mouseKey === null || !k || Number(k.dataset.s) === mouseKey) return
  noteOff(mouseKey)
  mouseKey = Number(k.dataset.s)
  noteOn(mouseKey)
})
addEventListener("pointerup", () => { if (mouseKey !== null) noteOff(mouseKey); mouseKey = null })

addEventListener("keydown", (e) => {
  if (e.target.matches?.("textarea, input[type=text]") || e.metaKey || e.ctrlKey) return
  if (e.code in KEYMAP) { e.preventDefault(); if (!e.repeat) noteOn(KEYMAP[e.code]); return }
  if (e.code === "ArrowLeft" || e.code === "ArrowRight") { e.preventDefault(); setOctave(octave + (e.code === "ArrowLeft" ? -1 : 1)) }
  if (e.code === "ArrowUp" || e.code === "ArrowDown") {
    e.preventDefault()
    const i = ALL.indexOf(cur) + (e.code === "ArrowUp" ? -1 : 1)
    select(ALL[(i + ALL.length) % ALL.length].id)
  }
  if (e.code === "Space") { e.preventDefault(); playPhrase() }
})
addEventListener("keyup", (e) => { if (e.code in KEYMAP) noteOff(KEYMAP[e.code]) })
addEventListener("blur", releaseAll)

function setOctave(o) {
  releaseAll()
  octave = Math.max(1, Math.min(6, o))
  $("#octv").textContent = octave
  buildKeyboard()
}

// ---------- 上の段 ----------
$("#vel").oninput = (e) => { vel = Number(e.target.value); $("#velv").textContent = vel.toFixed(2) }
$("#rev").oninput = (e) => { $("#revv").textContent = Number(e.target.value).toFixed(2); cs?.setControlChannel("rev", Number(e.target.value)) }
$("#octdn").onclick = () => setOctave(octave - 1)
$("#octup").onclick = () => setOctave(octave + 1)
$("#start").onclick = () => boot().catch((err) => { $("#status").textContent = "起動できませんでした: " + err.message; console.error(err) })

// ---------- 起動 ----------
try { layout = await navigator.keyboard?.getLayoutMap() } catch {}
await loadOrc()
const nRec = ALL.filter((it) => it.rec).length
$("#count").textContent = `組み込みの楽器命令 ${ALL.length - nRec} 音色 + 録音の楽器 ${nRec} 音色`
buildList()
await select(cur.id)
