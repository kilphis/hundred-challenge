import { INSTRUMENTS, TRACKS } from './defs'
import { playDrum, playTone } from './voices'
import type { Song, TrackId } from './types'

const TRACK_GAIN: Record<TrackId, number> = { m: 0.95, b: 0.9, d: 0.8, a: 0.6, p: 0.55 }

export interface Bus { input: Map<TrackId, GainNode>; tail: AudioNode }

/** トラックごとの音量(ミュート用) → コンプレッサー → dest */
export function makeBus(ctx: BaseAudioContext, dest: AudioNode, muted: Record<string, boolean>): Bus {
  const comp = ctx.createDynamicsCompressor()
  comp.threshold.value = -14; comp.ratio.value = 4; comp.attack.value = 0.005; comp.release.value = 0.15
  comp.connect(dest)
  const input = new Map<TrackId, GainNode>()
  for (const t of TRACKS) {
    const g = ctx.createGain()
    g.gain.value = muted[t.id] ? 0 : TRACK_GAIN[t.id]
    g.connect(comp)
    input.set(t.id, g)
  }
  return { input, tail: comp }
}
export function setMute(bus: Bus, id: TrackId, mute: boolean) {
  bus.input.get(id)!.gain.value = mute ? 0 : TRACK_GAIN[id]
}

export interface Ev { track: TrackId; t: number; dur: number; midi: number; vel: number }
export function flatten(song: Song, only?: TrackId): Ev[] {
  const out: Ev[] = []
  for (const tr of song.tracks) {
    if (only && tr.id !== only) continue
    for (const n of tr.notes) out.push({ track: tr.id, ...n })
  }
  return out.sort((a, b) => a.t - b.t)
}

/** 1音を when(AudioContext の秒)に鳴らす */
export function scheduleEvent(ctx: BaseAudioContext, bus: Bus, style: number, bright: number, ev: Ev, when: number, spb: number) {
  const idx = TRACKS.findIndex((t) => t.id === ev.track)
  const voice = INSTRUMENTS[style][idx].voice
  const v = { ctx, out: bus.input.get(ev.track)!, bright }
  if (ev.track === 'd') playDrum(v, voice, when, ev.midi, ev.vel)
  else playTone(v, voice, when, ev.dur * spb, ev.midi, ev.vel)
}
