import { flatten, makeBus, scheduleEvent } from './engine'
import { INSTRUMENTS, TRACKS } from './defs'
import type { Song, TrackId } from './types'

export function download(blob: Blob, name: string) {
  const a = document.createElement('a')
  a.href = URL.createObjectURL(blob)
  a.download = name
  document.body.appendChild(a); a.click(); a.remove()
  setTimeout(() => URL.revokeObjectURL(a.href), 4000)
}

// ---------- WAV(16bit・モノラル 44.1kHz)----------
export function encodeWav(data: Float32Array, sr: number): Blob {
  const buf = new ArrayBuffer(44 + data.length * 2), dv = new DataView(buf)
  const str = (o: number, s: string) => [...s].forEach((c, i) => dv.setUint8(o + i, c.charCodeAt(0)))
  str(0, 'RIFF'); dv.setUint32(4, 36 + data.length * 2, true); str(8, 'WAVE'); str(12, 'fmt ')
  dv.setUint32(16, 16, true); dv.setUint16(20, 1, true); dv.setUint16(22, 1, true)
  dv.setUint32(24, sr, true); dv.setUint32(28, sr * 2, true); dv.setUint16(32, 2, true); dv.setUint16(34, 16, true)
  str(36, 'data'); dv.setUint32(40, data.length * 2, true)
  for (let i = 0; i < data.length; i++) {
    const s = Math.max(-1, Math.min(1, data[i]))
    dv.setInt16(44 + i * 2, s < 0 ? s * 0x8000 : s * 0x7fff, true)
  }
  return new Blob([buf], { type: 'audio/wav' })
}

/** 画面の外で最後まで鳴らして波形にする(ミュート中のトラックは入れない) */
export async function renderWav(song: Song, o: { tempo: number; style: number; bright: number; muted: Record<string, boolean> }) {
  const sr = 44100, spb = 60 / o.tempo
  const secs = song.beats * spb + 2.5 // 余韻
  const ctx = new OfflineAudioContext(1, Math.ceil(secs * sr), sr)
  const bus = makeBus(ctx, ctx.destination, o.muted)
  for (const ev of flatten(song)) scheduleEvent(ctx, bus, o.style, o.bright, ev, 0.05 + ev.t * spb, spb)
  const out = (await ctx.startRendering()).getChannelData(0)
  // 無音の尾を切って、-1dBFS にそろえる
  let peak = 0
  for (let i = 0; i < out.length; i++) peak = Math.max(peak, Math.abs(out[i]))
  const k = peak > 0 ? 0.89 / peak : 1
  const y = new Float32Array(out.length)
  for (let i = 0; i < out.length; i++) y[i] = out[i] * k
  return encodeWav(y, sr)
}

// ---------- MIDI(SMF format 1)----------
const PPQ = 480
const vlq = (n: number) => {
  const b = [n & 0x7f]
  while ((n >>= 7)) b.unshift((n & 0x7f) | 0x80)
  return b
}
const be = (n: number, bytes: number) => Array.from({ length: bytes }, (_, i) => (n >> (8 * (bytes - 1 - i))) & 0xff)
const text = (s: string) => [...new TextEncoder().encode(s)]
const chunk = (id: string, body: number[]) => [...id].map((c) => c.charCodeAt(0)).concat(be(body.length, 4), body)

function trackBytes(events: { tick: number; order: number; bytes: number[] }[]) {
  events.sort((a, b) => a.tick - b.tick || a.order - b.order)
  const out: number[] = []
  let last = 0
  for (const e of events) { out.push(...vlq(e.tick - last), ...e.bytes); last = e.tick }
  out.push(0, 0xff, 0x2f, 0)
  return chunk('MTrk', out)
}

export function encodeMidi(song: Song, o: { tempo: number; style: number; muted: Record<string, boolean>; title: string }): Blob {
  const mpqn = Math.round(60_000_000 / o.tempo)
  const meta = trackBytes([
    { tick: 0, order: 0, bytes: [0xff, 0x03, ...vlq(text(o.title).length), ...text(o.title)] },
    { tick: 0, order: 1, bytes: [0xff, 0x51, 3, ...be(mpqn, 3)] },
    { tick: 0, order: 2, bytes: [0xff, 0x58, 4, 4, 2, 24, 8] },
  ])
  const tracks = [meta]
  const chan: Record<TrackId, number> = { m: 0, b: 1, d: 9, a: 2, p: 3 }
  for (const tr of song.tracks) {
    if (o.muted[tr.id]) continue
    const idx = TRACKS.findIndex((t) => t.id === tr.id), ch = chan[tr.id]
    const name = TRACKS[idx].name
    const ev: { tick: number; order: number; bytes: number[] }[] = [
      { tick: 0, order: 0, bytes: [0xff, 0x03, ...vlq(text(name).length), ...text(name)] },
    ]
    if (tr.id !== 'd') ev.push({ tick: 0, order: 1, bytes: [0xc0 | ch, INSTRUMENTS[o.style][idx].program] })
    for (const n of tr.notes) {
      const on = Math.round(n.t * PPQ), off = Math.max(on + 1, Math.round((n.t + n.dur) * PPQ))
      const vel = Math.max(1, Math.min(127, Math.round(20 + n.vel * 100)))
      ev.push({ tick: on, order: 3, bytes: [0x90 | ch, n.midi, vel] }, { tick: off, order: 2, bytes: [0x80 | ch, n.midi, 0] })
    }
    tracks.push(trackBytes(ev))
  }
  const head = chunk('MThd', [...be(1, 2), ...be(tracks.length, 2), ...be(PPQ, 2)])
  return new Blob([new Uint8Array([...head, ...tracks.flat()])], { type: 'audio/midi' })
}
