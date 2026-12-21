import { describe, expect, it } from 'vitest'
import { analyze } from './analyze'
import { yin } from './yin'

const SR = 44100
// 合成した鼻歌: [midi, 秒] の並び。ビブラートと小さな音量の揺れつき
function hum(seq: [number, number][], tune = 0): Float32Array {
  const total = seq.reduce((s, [, d]) => s + d + 0.06, 0)
  const out = new Float32Array(Math.floor(total * SR))
  let t0 = 0, ph = 0
  for (const [m, d] of seq) {
    const n = Math.floor(d * SR)
    for (let i = 0; i < n; i++) {
      const t = i / SR
      const f = 440 * Math.pow(2, (m + tune - 69) / 12) * (1 + 0.006 * Math.sin(2 * Math.PI * 5 * t))
      ph += (2 * Math.PI * f) / SR
      const env = Math.min(1, t / 0.03, (d - t) / 0.03)
      out[t0 + i] = env * 0.3 * (Math.sin(ph) + 0.4 * Math.sin(2 * ph) + 0.2 * Math.sin(3 * ph))
    }
    t0 += n + Math.floor(0.06 * SR)
  }
  return out
}

describe('yin', () => {
  it('純音の周波数を当てる', () => {
    const buf = new Float32Array(2048)
    for (let i = 0; i < buf.length; i++) buf[i] = Math.sin((2 * Math.PI * 220 * i) / SR)
    const r = yin(buf, SR)
    expect(Math.abs(r.f0 - 220)).toBeLessThan(1)
    expect(r.clarity).toBeGreaterThan(0.9)
  })
})

describe('analyze', () => {
  // C メジャー: E4 E4 G4 A4 G4 E4 D4 C4 を 120BPM の四分音符(0.5秒)で
  const seq: [number, number][] = [64, 64, 67, 69, 67, 64, 62, 60].map((m) => [m, 0.45] as [number, number])
  it('音の数・音高・キーを取り出す', () => {
    const a = analyze(hum(seq), SR)
    expect(a.notes.map((n) => n.midi)).toEqual([64, 64, 67, 69, 67, 64, 62, 60])
    expect(a.keyPc).toBe(0)
    expect(a.minor).toBe(false)
  })
  it('全体が少し外れていても同じ音に寄る(30セント高く)', () => {
    const a = analyze(hum(seq, 0.3), SR)
    expect(a.notes.map((n) => n.midi)).toEqual([64, 64, 67, 69, 67, 64, 62, 60])
  })
  it('テンポが近く、拍に量子化される', () => {
    const a = analyze(hum(seq), SR)
    expect(a.bpm).toBeGreaterThan(105)
    expect(a.bpm).toBeLessThan(135)
    for (const n of a.notes) expect((n.t * 4) % 1).toBe(0)
  })
  it('無音からは音が出ない', () => {
    expect(analyze(new Float32Array(SR * 2), SR).notes.length).toBe(0)
  })
})
