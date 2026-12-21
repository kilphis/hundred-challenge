import { describe, expect, it } from 'vitest'
import { arrange, fitPhrase } from './arrange'
import { demoAnalysis } from './demo'

const P = { scene: 0, style: 0, tempo: 120, bright: 60, intense: 70, seed: 1 }
const a = demoAnalysis()

describe('arrange', () => {
  it('16小節・5トラック・コード16個', () => {
    const s = arrange(a.notes, 0, false, P)
    expect(s.beats).toBe(64)
    expect(s.tracks.map((t) => t.id)).toEqual(['m', 'b', 'd', 'a', 'p'])
    expect(s.chords).toHaveLength(16)
    expect(s.sections.map((x) => x.bars)).toEqual([2, 4, 4, 4, 2])
  })
  it('全シーン×全強さで音が曲の外に出ない', () => {
    for (let scene = 0; scene < 5; scene++) for (const intense of [0, 50, 100]) {
      const s = arrange(a.notes, 0, false, { ...P, scene, intense })
      for (const t of s.tracks) for (const n of t.notes) {
        expect(n.t).toBeGreaterThanOrEqual(0)
        expect(n.t + n.dur).toBeLessThanOrEqual(64.01)
        expect(n.midi).toBeGreaterThan(20)
        expect(n.midi).toBeLessThan(120)
      }
    }
  })
  it('同じ種なら同じ曲・種が違えば変わる', () => {
    const j = (p: typeof P) => JSON.stringify(arrange(a.notes, 0, false, p).tracks)
    expect(j(P)).toBe(j({ ...P }))
    expect(j(P)).not.toBe(j({ ...P, seed: 2 }))
  })
  it('Aメロは鼻歌そのまま', () => {
    const m = arrange(a.notes, 0, false, P).tracks[0].notes.filter((n) => n.t >= 8 && n.t < 24)
    expect(m.map((n) => n.midi)).toEqual(a.notes.map((n) => n.midi))
  })
  it('短い鼻歌は繰り返して4小節にする', () => {
    const ph = fitPhrase([{ id: 1, t: 0, len: 1, midi: 60 }, { id: 2, t: 1, len: 1, midi: 62 }])
    expect(ph.map((n) => n.t)).toEqual([0, 1, 4, 5, 8, 9, 12, 13])
  })
  it('鼻歌が空でも落ちない', () => {
    expect(() => arrange([], 0, false, P)).not.toThrow()
  })
})

import { encodeMidi, encodeWav } from './exporter'
describe('書き出し', () => {
  it('MIDI は MThd・format 1・トラック数が合う', async () => {
    const s = arrange(a.notes, 0, false, P)
    const buf = new Uint8Array(await encodeMidi(s, { tempo: 120, style: 0, muted: {}, title: 't' }).arrayBuffer())
    expect(String.fromCharCode(...buf.slice(0, 4))).toBe('MThd')
    expect((buf[8] << 8) | buf[9]).toBe(1)
    expect((buf[10] << 8) | buf[11]).toBe(6) // テンポ用 + 5トラック
    expect((buf[12] << 8) | buf[13]).toBe(480)
  })
  it('ミュートしたトラックは MIDI に入らない', async () => {
    const s = arrange(a.notes, 0, false, P)
    const buf = new Uint8Array(await encodeMidi(s, { tempo: 120, style: 0, muted: { d: true }, title: 't' }).arrayBuffer())
    expect((buf[10] << 8) | buf[11]).toBe(5)
  })
  it('WAV は RIFF ヘッダと長さ', async () => {
    const b = new Uint8Array(await encodeWav(new Float32Array(100), 44100).arrayBuffer())
    expect(String.fromCharCode(...b.slice(0, 4))).toBe('RIFF')
    expect(b.length).toBe(44 + 200)
  })
})
