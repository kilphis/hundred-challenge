// 効果音。音のファイルは使わず、Web Audio でその場で合成する(置き場も出どころも要らない)。
//   SFX.play("eat", { stage: "good", pan: -0.4, g: 0.6 })  1回鳴らす(pan: -1 左〜1 右 / g: 音量の倍率)
//   SFX.sizzle(0〜1)                                        網の焼ける音(連続)の大きさ。0 で止まる
// 最初のクリックかキー入力より前は鳴らない(ブラウザの自動再生の制限)。
// 音の形は下の DEFS だけ。聴き比べは /sfx_check.html。
const SFX = (() => {
  let ctx = null, master = null, vol = parseFloat(localStorage.yk_vol ?? "0.7")
  const R = (a, b) => a + Math.random() * (b - a)
  const noiseBuf = (c) => {
    const b = c.createBuffer(1, c.sampleRate * 2, c.sampleRate), d = b.getChannelData(0)
    for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1
    return b
  }

  // 音の部品。tone = 音程のある音 / noise = 雑音(フィルターで形を作る)。at は鳴らし始めからの秒
  function kit(c, out, t0) {
    const nb = c._nb || (c._nb = noiseBuf(c))
    const to = (node, pan) => {
      if (!pan) return node.connect(out)
      const p = c.createStereoPanner(); p.pan.value = Math.max(-1, Math.min(1, pan))
      node.connect(p); p.connect(out)
    }
    const env = (v, t, a, peak, d) => {
      v.gain.setValueAtTime(0.0001, t); v.gain.linearRampToValueAtTime(peak, t + a); v.gain.exponentialRampToValueAtTime(0.0001, t + a + d)
    }
    return {
      tone({ at = 0, f = 440, f2, type = "sine", a = 0.004, d = 0.15, g = 0.2, pan = 0, lp }) {
        const t = t0 + at, o = c.createOscillator(), v = c.createGain()
        o.type = type; o.frequency.setValueAtTime(f, t)
        if (f2) o.frequency.exponentialRampToValueAtTime(f2, t + a + d)
        env(v, t, a, g, d)
        if (lp) { const q = c.createBiquadFilter(); q.type = "lowpass"; q.frequency.value = lp; o.connect(q); q.connect(v) } else o.connect(v)
        to(v, pan); o.start(t); o.stop(t + a + d + 0.05)
      },
      noise({ at = 0, type = "bandpass", f = 2000, f2, q = 1, a = 0.003, d = 0.1, g = 0.2, pan = 0 }) {
        const t = t0 + at, s = c.createBufferSource(), fl = c.createBiquadFilter(), v = c.createGain()
        s.buffer = nb; fl.type = type; fl.Q.value = q; fl.frequency.setValueAtTime(f, t)
        if (f2) fl.frequency.exponentialRampToValueAtTime(f2, t + a + d)
        env(v, t, a, g, d)
        s.connect(fl); fl.connect(v); to(v, pan); s.start(t, R(0, 1.5), a + d + 0.05)
      },
    }
  }

  // ---- 音の形(ここだけ直せばよい) ----
  const DEFS = {
    // 画面
    click: (k) => { k.tone({ f: 1100, f2: 700, d: 0.035, g: 0.16 }); k.noise({ type: "highpass", f: 4000, d: 0.012, g: 0.05 }) },
    join: (k) => { k.tone({ f: 660, type: "triangle", d: 0.25, g: 0.2 }); k.tone({ at: 0.09, f: 990, type: "triangle", d: 0.35, g: 0.18 }) },
    start: (k) => { // 「焼きはじめる」: 炭に火が入る「ボッ」→ 明るい和音
      k.noise({ type: "lowpass", f: 300, f2: 2600, a: 0.15, d: 0.45, g: 0.55 })
      k.tone({ f: 100, f2: 40, d: 0.4, g: 0.5 })
      k.noise({ at: 0.1, type: "highpass", f: 3000, a: 0.05, d: 1.1, g: 0.16 })
      ;[523, 659, 784, 1047].forEach((f, i) => k.tone({ at: 0.3 + i * 0.09, f, type: "triangle", d: 0.35, g: 0.15 }))
    },
    back: (k) => { k.tone({ f: 600, f2: 380, type: "triangle", d: 0.18, g: 0.16 }) },
    // 肉
    grab: (k, o) => { // トングでつまむ「カチッ」
      k.noise({ f: 3800, q: 2.5, d: 0.025, g: 0.4, pan: o.pan })
      k.tone({ f: 2600, f2: 1700, type: "square", d: 0.03, g: 0.035, pan: o.pan })
      k.noise({ at: 0.055, f: 5200, q: 2, d: 0.018, g: 0.28, pan: o.pan })
    },
    over: (k) => { k.tone({ f: 620, f2: 880, d: 0.09, g: 0.11 }) }, // 自分の席の上に来た
    put: (k, o) => { // 網にもどす「ぺた」+「ジュッ」
      k.tone({ f: 150, f2: 60, d: 0.1, g: 0.42, pan: o.pan })
      k.noise({ f: 1400, q: 0.7, d: 0.09, g: 0.28, pan: o.pan })
      k.noise({ at: 0.03, type: "highpass", f: 4500, d: 0.3, g: 0.12, pan: o.pan })
    },
    place: (k) => { // 新しい肉がまとめて網に乗る
      for (let i = 0; i < 5; i++) {
        const p = R(-0.6, 0.6)
        k.tone({ at: i * 0.07 + R(0, 0.03), f: R(110, 170), f2: 60, d: 0.08, g: 0.26, pan: p })
        k.noise({ at: i * 0.07, f: R(1000, 1800), d: 0.08, g: 0.18, pan: p })
      }
      k.noise({ at: 0.05, type: "highpass", f: 3500, a: 0.02, d: 0.7, g: 0.18 })
    },
    eat: (k, o) => { // 食べる。焼き加減で口あたりと「感想」が変わる(良=サクッ+明るい / 生=ぬるっ+うーん / 焦=ガリッ+にがい)
      const st = o.stage || "good", p = o.pan, raw = st === "raw", burnt = st === "burnt"
      k.tone({ f: raw ? 200 : 300, f2: 100, d: 0.1, g: 0.4, pan: p })
      k.noise({ f: raw ? 700 : 1100, q: 0.8, d: 0.07, g: 0.45, pan: p })
      const n = burnt ? 5 : raw ? 1 : 3, c = burnt ? 1.6 : raw ? 0.5 : 1
      for (let i = 0; i < n; i++) k.noise({ at: 0.03 + i * R(0.025, 0.04), type: "highpass", f: 2200 * c, q: 0.7, a: 0.001, d: 0.025, g: 0.2 * c, pan: p })
      if (st === "good") { k.tone({ at: 0.1, f: 784, type: "triangle", d: 0.25, g: 0.14, pan: p }); k.tone({ at: 0.18, f: 1175, type: "triangle", d: 0.4, g: 0.14, pan: p }) }
      else if (raw) k.tone({ at: 0.1, f: 220, f2: 170, type: "triangle", d: 0.3, g: 0.12, pan: p })
      else k.tone({ at: 0.08, f: 180, f2: 90, type: "sawtooth", lp: 700, d: 0.4, g: 0.14, pan: p })
    },
    chew: (k, o) => { for (let i = 0; i < 3; i++) k.noise({ at: i * 0.27, type: "lowpass", f: 430, q: 0.7, a: 0.012, d: 0.09, g: 0.26, pan: o.pan }) }, // もぐもぐ(口の中でこもった音を3回)
    gulp: (k) => { k.tone({ f: 250, f2: 120, d: 0.13, g: 0.22 }); k.tone({ at: 0.07, f: 520, f2: 880, type: "triangle", d: 0.12, g: 0.08 }) }, // ごくん → またトングを持てる
    busy: (k, o) => { k.tone({ f: 240, type: "square", lp: 900, d: 0.05, g: 0.07, pan: o.pan }); k.tone({ at: 0.09, f: 196, type: "square", lp: 900, d: 0.07, g: 0.07, pan: o.pan }) }, // もぐもぐ中でつかめない「ぶっぶ」
    ready: (k, o) => { k.tone({ f: 1760, d: 0.4, g: 0.1, pan: o.pan }); k.tone({ at: 0.06, f: 2349, d: 0.4, g: 0.07, pan: o.pan }) }, // 食べごろ「ちりん」
    burnt: (k, o) => { // 焦げた「ジュッ…」
      k.noise({ type: "lowpass", f: 900, d: 0.35, g: 0.28, pan: o.pan })
      k.tone({ f: 120, f2: 60, d: 0.3, g: 0.22, pan: o.pan })
      for (let i = 0; i < 3; i++) k.noise({ at: 0.05 + i * 0.07, type: "highpass", f: 3000, a: 0.001, d: 0.02, g: 0.16, pan: o.pan })
    },
    finish: (k) => { // ぜんぶ食べた
      ;[523, 659, 784, 1047].forEach((f, i) => k.tone({ at: i * 0.1, f, type: "triangle", d: 0.3, g: 0.17 }))
      k.tone({ at: 0.4, f: 2093, d: 0.7, g: 0.07 })
    },
  }

  // ---- 本体 ----
  function play(name, o = {}) {
    if (!ctx || ctx.state !== "running" || !DEFS[name]) return
    const v = ctx.createGain(); v.gain.value = o.g ?? 1; v.connect(master)
    DEFS[name](kit(ctx, v, ctx.currentTime + 0.005), o)
  }
  // 窓なしで確かめる用: 音を OfflineAudioContext で作って、波形(Float32Array)を返す
  async function render(name, o = {}, sec = 2) {
    const c = new OfflineAudioContext(1, 44100 * sec, 44100)
    DEFS[name](kit(c, c.destination, 0), o)
    return (await c.startRendering()).getChannelData(0)
  }

  // 網の焼ける連続音(ざあっという雑音+炭の低いうなり)と、ときどきはぜる「パチッ」
  const amb = { level: 0, hiss: null, rumble: null, timer: 0 }
  function ambStart() {
    if (amb.hiss || !ctx) return
    const mk = (type, f, peakGain) => {
      const s = ctx.createBufferSource(), fl = ctx.createBiquadFilter(), v = ctx.createGain()
      s.buffer = noiseBuf(ctx); s.loop = true; fl.type = type; fl.frequency.value = f; v.gain.value = 0
      s.connect(fl); fl.connect(v); v.connect(master); s.start()
      return { v, peak: peakGain }
    }
    amb.hiss = mk("highpass", 3200, 0.045)
    amb.rumble = mk("lowpass", 170, 0.05)
    amb.timer = setInterval(crackle, 80)
  }
  function crackle() {
    if (!ctx || ctx.state !== "running" || document.hidden || amb.level < 0.03 || Math.random() > amb.level * 0.6) return
    const v = ctx.createGain(); v.gain.value = 1; v.connect(master)
    kit(ctx, v, ctx.currentTime).noise({ f: R(2500, 9000), q: R(1, 3), a: 0.001, d: R(0.015, 0.05), g: R(0.05, 0.14) * amb.level, pan: R(-0.7, 0.7) })
  }
  function sizzle(level) {
    amb.level = Math.max(0, Math.min(1, level))
    if (!ctx || ctx.state !== "running") return
    ambStart()
    const t = ctx.currentTime
    for (const a of [amb.hiss, amb.rumble]) a.v.gain.setTargetAtTime(document.hidden ? 0 : amb.level * a.peak, t, 0.25)
  }

  // ---- 音量(左下の小さな部品。ブラウザの自動再生制限のため、最初の操作で音を起こす) ----
  const api = { play, render, sizzle, names: Object.keys(DEFS), autoClick: true, get volume() { return vol }, setVolume }
  function setVolume(x) {
    vol = Math.max(0, Math.min(1, x)); localStorage.yk_vol = vol
    if (master) master.gain.setTargetAtTime(vol, ctx.currentTime, 0.03)
    const r = document.getElementById("sndv"), b = document.getElementById("sndb")
    if (r) r.value = vol
    if (b) b.dataset.off = vol === 0 ? "1" : ""
  }
  function unlock() {
    if (!ctx) {
      const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return
      ctx = new AC(); master = ctx.createGain(); master.gain.value = vol
      const comp = ctx.createDynamicsCompressor() // 重なっても割れないように
      master.connect(comp); comp.connect(ctx.destination)
    }
    if (ctx.state === "suspended") ctx.resume()
  }
  let lastVol = 0.7
  function mountUI() {
    const d = document.createElement("div"); d.className = "snd"
    d.innerHTML = `<button id="sndb" title="音を切る/入れる" aria-label="音を切る/入れる"><svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 9v6h4l5 4V5L8 9z" fill="currentColor"/><path class="w" d="M16.5 8.5a5 5 0 0 1 0 7M19 6a8.5 8.5 0 0 1 0 12"/><path class="x" d="M17 9l5 6M22 9l-5 6"/></svg></button>
      <input id="sndv" type="range" min="0" max="1" step="0.05" value="${vol}" aria-label="音量">`
    document.body.appendChild(d)
    document.getElementById("sndb").onclick = () => { if (vol > 0) { lastVol = vol; setVolume(0) } else setVolume(lastVol || 0.7) }
    document.getElementById("sndv").oninput = (e) => setVolume(+e.target.value)
    setVolume(vol)
  }
  document.addEventListener("DOMContentLoaded", mountUI)
  // どの操作でも音を起こす。ボタンは押した瞬間に「カチ」(押せないボタン・音量の部品は鳴らさない)
  document.addEventListener("pointerdown", (e) => {
    unlock()
    const b = e.target.closest && e.target.closest("button")
    if (api.autoClick && b && !b.disabled && !b.closest(".snd")) play("click")
  }, true)
  document.addEventListener("keydown", unlock, true)
  return api
})()
