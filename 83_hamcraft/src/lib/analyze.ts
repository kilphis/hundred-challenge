import { yin } from './yin'
import { detectKey, snapToScale } from './theory'
import type { Analysis, Note } from './types'

const median = (a: number[]) => {
  const s = [...a].sort((x, y) => x - y)
  return s.length ? s[s.length >> 1] : 0
}
const pct = (a: number[], p: number) => {
  const s = [...a].sort((x, y) => x - y)
  return s.length ? s[Math.min(s.length - 1, Math.floor(s.length * p))] : 0
}
const midiOf = (f: number) => 69 + 12 * Math.log2(f / 440)

export const MAX_BEATS = 16 // 鼻歌として使う長さ = 4小節

/** 生の波形 → フレームごとの音程 → 音符(拍・16分に量子化・音階に寄せる) */
export function analyze(samples: Float32Array, sr: number): Analysis {
  // 1) 間引き(平均で 16kHz 前後に)。YIN の計算量を抑える
  const D = Math.max(1, Math.floor(sr / 16000))
  const srd = sr / D
  const n = Math.floor(samples.length / D)
  const x = new Float32Array(n)
  for (let i = 0; i < n; i++) {
    let s = 0
    for (let k = 0; k < D; k++) s += samples[i * D + k]
    x[i] = s / D
  }

  // 2) フレームごとに YIN
  const N = Math.round(srd * 0.064) // 窓 64ms
  const hop = Math.round(srd * 0.012) // 12ms
  const rms: number[] = [], midi: number[] = [], clarity: number[] = []
  for (let st = 0; st + N <= n; st += hop) {
    const fr = x.subarray(st, st + N)
    let e = 0
    for (let i = 0; i < N; i++) e += fr[i] * fr[i]
    const r = Math.sqrt(e / N)
    void r
    // 音量は短い窓(24ms)で測る。同じ音を繰り返すときの小さな切れ目を見逃さない
    const c = N >> 1, hw = Math.round(srd * 0.012)
    let e2 = 0
    for (let i = c - hw; i < c + hw; i++) e2 += fr[i] * fr[i]
    rms.push(Math.sqrt(e2 / (2 * hw)))
    const res = r > 1e-4 ? yin(fr, srd) : { f0: 0, clarity: 0 }
    midi.push(res.f0 > 0 ? midiOf(res.f0) : NaN)
    clarity.push(res.clarity)
  }
  const dt = hop / srd
  const gate = Math.max(0.004, pct(rms, 0.9) * 0.15)
  // 近くの最大音量の 35% を割ったら切れ目とみなす
  const localMax = rms.map((_, i) => {
    let mx = 0
    for (let k = -12; k <= 12; k++) mx = Math.max(mx, rms[i + k] ?? 0)
    return mx
  })
  const voiced = midi.map((m, i) => !Number.isNaN(m) && rms[i] > gate && rms[i] > localMax[i] * 0.35 && clarity[i] > 0.75)

  // 3) 近傍の中央値でならす(オクターブ飛びの一発ものを消す)
  const sm = midi.map((m, i) => {
    if (!voiced[i]) return NaN
    const w: number[] = []
    for (let k = -2; k <= 2; k++) if (voiced[i + k]) w.push(midi[i + k])
    return median(w)
  })

  // 4) 区切って音にする: 無声が3フレーム続く / 音程が 0.8 半音以上ずれて3フレーム続く
  type Seg = { s: number; e: number; vals: number[] }
  const segs: Seg[] = []
  let cur = null as Seg | null, gap = 0, dev: number[] = [], devStart = -1
  const close = () => { if (cur && cur.vals.length >= 4) segs.push(cur); cur = null; dev = [] }
  for (let i = 0; i < sm.length; i++) {
    if (Number.isNaN(sm[i])) {
      if (++gap >= 3) close()
      continue
    }
    gap = 0
    if (!cur) { cur = { s: i, e: i, vals: [sm[i]] }; continue }
    const ref = median(cur.vals.slice(-8))
    if (Math.abs(sm[i] - ref) > 0.8) {
      if (!dev.length) devStart = i
      dev.push(sm[i])
      if (dev.length >= 3) {
        const nv = dev.slice()
        cur.e = devStart - 1
        close()
        cur = { s: devStart, e: i, vals: nv }
        dev = []
      }
    } else {
      dev = []
      cur.vals.push(sm[i]); cur.e = i
    }
  }
  close()

  // 5) 全体のチューニングのずれ(半音に対する端数の平均)を引く
  const fr: number[] = []
  for (const sg of segs) for (const v of sg.vals) fr.push(v - Math.round(v))
  const off = fr.length ? fr.reduce((a, b) => a + b, 0) / fr.length : 0
  const centsDev = fr.length ? Math.round((fr.reduce((a, b) => a + Math.abs(b - off), 0) / fr.length) * 100) : 0

  // 6) キー(長さ重みの音高クラス)→ 音階に寄せる
  const weights = new Array(12).fill(0)
  for (const sg of segs) {
    const m = Math.round(median(sg.vals) - off)
    weights[((m % 12) + 12) % 12] += sg.vals.length
  }
  // 終わりの音は主音であることが多いので、重みを倍にする
  if (segs.length) {
    const last = segs[segs.length - 1]
    weights[((Math.round(median(last.vals) - off) % 12) + 12) % 12] += last.vals.length * 1.5
  }
  const key = segs.length ? detectKey(weights) : { pc: 0, minor: false }

  // 7) テンポ: 音の始まりが拍のマス目に最もそろうBPM(100〜140 をやや優先)
  const onsets = segs.map((sg) => (sg.s - segs[0].s) * dt)
  let bpm = 120
  if (onsets.length >= 3) {
    let best = -9
    for (let b = 70; b <= 180; b += 0.5) {
      const P = 60 / b
      let s1 = 0, s2 = 0
      for (const t of onsets) { s1 += Math.cos((2 * Math.PI * t) / P); s2 += Math.cos((4 * Math.PI * t) / P) }
      const sc = s1 / onsets.length + 0.5 * (s2 / onsets.length) - ((b - 120) / 60) ** 2 * 0.15
      if (sc > best) { best = sc; bpm = b }
    }
    bpm = Math.round(bpm)
  }

  // 8) 拍に量子化。重なりを切り、4小節をこえる分は捨てる
  const q = (v: number) => Math.round(v * 4) / 4
  const notes: Note[] = []
  segs.forEach((sg, i) => {
    const t = q(((sg.s - segs[0].s) * dt * bpm) / 60)
    const end = q((((sg.e + 1) - segs[0].s) * dt * bpm) / 60)
    if (t >= MAX_BEATS) return
    const m = snapToScale(Math.round(median(sg.vals) - off), key.pc, key.minor)
    notes.push({ id: i + 1, t, len: Math.max(0.25, Math.min(end, MAX_BEATS) - t), midi: m })
  })
  for (let i = 0; i < notes.length - 1; i++) {
    notes[i].len = Math.max(0.25, Math.min(notes[i].len, notes[i + 1].t - notes[i].t))
  }
  const ok = notes.filter((nt, i) => i === 0 || nt.t > notes[i - 1].t)

  const contour: { t: number; midi: number }[] = []
  if (segs.length) {
    for (let i = 0; i < sm.length; i += 2) {
      if (Number.isNaN(sm[i])) continue
      const t = ((i - segs[0].s) * dt * bpm) / 60
      if (t >= 0 && t <= MAX_BEATS) contour.push({ t, midi: sm[i] - off })
    }
  }

  // 音量の形(72本)
  const env: number[] = []
  const per = Math.max(1, rms.length / 72)
  for (let b = 0; b < 72; b++) {
    let mx = 0
    for (let i = Math.floor(b * per); i < Math.min(rms.length, Math.floor((b + 1) * per)); i++) mx = Math.max(mx, rms[i])
    env.push(mx)
  }
  const peak = Math.max(...env, 1e-6)

  return {
    notes: ok, keyPc: key.pc, minor: key.minor, bpm, centsDev,
    durationSec: samples.length / sr, contour, env: env.map((v) => v / peak),
  }
}
