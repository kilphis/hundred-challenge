// 全部その場で合成する(サンプル音源なし)。リアルタイムでもオフライン書き出しでも同じ関数を使う
import { midiToHz } from './theory'

export interface VoiceCtx { ctx: BaseAudioContext; out: AudioNode; bright: number }

const noiseBufs = new WeakMap<BaseAudioContext, AudioBuffer>()
function noise(ctx: BaseAudioContext) {
  let b = noiseBufs.get(ctx)
  if (!b) {
    b = ctx.createBuffer(1, ctx.sampleRate, ctx.sampleRate)
    const d = b.getChannelData(0)
    let s = 12345
    for (let i = 0; i < d.length; i++) { s = (s * 1664525 + 1013904223) >>> 0; d[i] = (s / 2147483648) - 1 }
    noiseBufs.set(ctx, b)
  }
  return b
}

const waves = new WeakMap<BaseAudioContext, Map<number, PeriodicWave>>()
function pulse(ctx: BaseAudioContext, duty: number) {
  let m = waves.get(ctx)
  if (!m) waves.set(ctx, (m = new Map()))
  let w = m.get(duty)
  if (!w) {
    const N = 64, re = new Float32Array(N), im = new Float32Array(N)
    for (let n = 1; n < N; n++) {
      re[n] = (2 / (n * Math.PI)) * Math.sin(n * Math.PI * duty)
      im[n] = (2 / (n * Math.PI)) * (1 - Math.cos(n * Math.PI * duty))
    }
    w = ctx.createPeriodicWave(re, im)
    m.set(duty, w)
  }
  return w
}

type OscType = OscillatorType | number
function osc(c: BaseAudioContext, type: OscType, hz: number, t0: number, t1: number, detune = 0) {
  const o = c.createOscillator()
  if (typeof type === 'number') o.setPeriodicWave(pulse(c, type)); else o.type = type
  o.frequency.value = hz
  o.detune.value = detune
  o.start(t0); o.stop(t1)
  return o
}

/** ADSR の音量包絡。戻り値は音が消える時刻 */
function adsr(c: BaseAudioContext, p: AudioParam, t0: number, dur: number, a: number, d: number, s: number, r: number, peak: number) {
  const hold = t0 + Math.max(dur, a + d)
  p.setValueAtTime(0, t0)
  p.linearRampToValueAtTime(peak, t0 + a)
  p.linearRampToValueAtTime(peak * s, t0 + a + d)
  p.setValueAtTime(peak * s, hold)
  p.linearRampToValueAtTime(0, hold + r)
  return hold + r + 0.02
}
/** 弾く音(すぐ最大、あとは指数で減衰) */
function decay(p: AudioParam, t0: number, peak: number, len: number) {
  p.setValueAtTime(0.0001, t0)
  p.linearRampToValueAtTime(peak, t0 + 0.004)
  p.exponentialRampToValueAtTime(0.0001, t0 + len)
  return t0 + len + 0.02
}
function chain(c: BaseAudioContext, out: AudioNode, ...nodes: AudioNode[]) {
  nodes.reduce((a, b) => (a.connect(b), b))
  nodes[nodes.length - 1].connect(out)
}
function lowpass(c: BaseAudioContext, hz: number, q = 0.7) {
  const f = c.createBiquadFilter(); f.type = 'lowpass'; f.frequency.value = hz; f.Q.value = q; return f
}
function gain(c: BaseAudioContext) { return c.createGain() }
function vibrato(c: BaseAudioContext, o: OscillatorNode, t0: number, t1: number, rate: number, cents: number, delay: number) {
  const l = osc(c, 'sine', rate, t0, t1), g = gain(c)
  g.gain.setValueAtTime(0, t0); g.gain.linearRampToValueAtTime(cents, t0 + delay + 0.3)
  l.connect(g); g.connect(o.detune)
}

// ---- メロディ・ベース・アルペジオ・パッド ----
type Fn = (v: VoiceCtx, t0: number, dur: number, hz: number, vel: number) => void

const tones: Record<string, Fn> = {
  pulse25: (v, t0, dur, hz, vel) => {
    const g = gain(v.ctx), end = adsr(v.ctx, g.gain, t0, dur, 0.004, 0.06, 0.65, 0.05, 0.2 * vel)
    const o = osc(v.ctx, 0.25, hz, t0, end); vibrato(v.ctx, o, t0, end, 5.5, 8, 0.2)
    chain(v.ctx, v.out, o, g)
  },
  pulse125: (v, t0, dur, hz, vel) => {
    const g = gain(v.ctx), end = adsr(v.ctx, g.gain, t0, dur, 0.002, 0.05, 0.4, 0.03, 0.14 * vel)
    chain(v.ctx, v.out, osc(v.ctx, 0.125, hz, t0, end), g)
  },
  tri: (v, t0, dur, hz, vel) => {
    const g = gain(v.ctx), end = adsr(v.ctx, g.gain, t0, dur, 0.004, 0.04, 0.85, 0.04, 0.42 * vel)
    chain(v.ctx, v.out, osc(v.ctx, 'triangle', hz, t0, end), g)
  },
  sine: (v, t0, dur, hz, vel) => {
    const g = gain(v.ctx), end = adsr(v.ctx, g.gain, t0, dur, 0.25, 0.2, 0.7, 0.6, 0.13 * vel)
    chain(v.ctx, v.out, osc(v.ctx, 'sine', hz, t0, end), g)
  },
  fm: (v, t0, dur, hz, vel) => {
    const g = gain(v.ctx), end = adsr(v.ctx, g.gain, t0, dur, 0.008, 0.15, 0.6, 0.12, 0.26 * vel)
    const car = osc(v.ctx, 'sine', hz, t0, end), mod = osc(v.ctx, 'sine', hz * 2, t0, end), mg = gain(v.ctx)
    mg.gain.setValueAtTime(hz * 2.4, t0); mg.gain.exponentialRampToValueAtTime(hz * 0.5, t0 + 0.3)
    mod.connect(mg); mg.connect(car.frequency)
    chain(v.ctx, v.out, car, g)
  },
  synbass: (v, t0, dur, hz, vel) => {
    const g = gain(v.ctx), end = adsr(v.ctx, g.gain, t0, dur, 0.005, 0.12, 0.55, 0.06, 0.4 * vel)
    const f = lowpass(v.ctx, 1200 + v.bright * 8, 5)
    f.frequency.setValueAtTime(300 + v.bright * 18, t0); f.frequency.exponentialRampToValueAtTime(160, t0 + 0.25)
    chain(v.ctx, v.out, osc(v.ctx, 'sawtooth', hz, t0, end), f, g)
  },
  arpsaw: (v, t0, dur, hz, vel) => {
    const g = gain(v.ctx), end = adsr(v.ctx, g.gain, t0, dur, 0.003, 0.1, 0.25, 0.05, 0.16 * vel)
    chain(v.ctx, v.out, osc(v.ctx, 'sawtooth', hz, t0, end), lowpass(v.ctx, 1200 + v.bright * 40), g)
  },
  strpad: (v, t0, dur, hz, vel) => strings(v, t0, dur, hz, vel, 0.5, 0),
  strpad2: (v, t0, dur, hz, vel) => strings(v, t0, dur, hz, vel, 0.3, 5.5),
  flute: (v, t0, dur, hz, vel) => {
    const g = gain(v.ctx), end = adsr(v.ctx, g.gain, t0, dur, 0.06, 0.1, 0.8, 0.12, 0.3 * vel)
    const o = osc(v.ctx, 'sine', hz, t0, end), h = osc(v.ctx, 'sine', hz * 2, t0, end), hg = gain(v.ctx)
    hg.gain.value = 0.18; vibrato(v.ctx, o, t0, end, 5.2, 9, 0.25)
    h.connect(hg); hg.connect(g)
    const n = v.ctx.createBufferSource(); n.buffer = noise(v.ctx); n.loop = true
    const bp = v.ctx.createBiquadFilter(); bp.type = 'bandpass'; bp.frequency.value = hz * 2; bp.Q.value = 3
    const ng = gain(v.ctx); ng.gain.value = 0.05
    n.start(t0); n.stop(end); chain(v.ctx, g, n, bp, ng)
    chain(v.ctx, v.out, o, g)
  },
  contrabass: (v, t0, dur, hz, vel) => {
    const g = gain(v.ctx), end = adsr(v.ctx, g.gain, t0, dur, 0.04, 0.1, 0.8, 0.15, 0.4 * vel)
    const f = lowpass(v.ctx, 380 + v.bright * 4, 1)
    chain(v.ctx, v.out, osc(v.ctx, 'sawtooth', hz, t0, end), f, g)
    osc(v.ctx, 'triangle', hz, t0, end).connect(g)
  },
  harp: (v, t0, _d, hz, vel) => {
    const g = gain(v.ctx), end = decay(g.gain, t0, 0.3 * vel, 1.2)
    chain(v.ctx, v.out, osc(v.ctx, 'triangle', hz, t0, end), g)
    const o2 = osc(v.ctx, 'sine', hz * 2, t0, end), g2 = gain(v.ctx); g2.gain.value = 0.3; o2.connect(g2); g2.connect(g)
  },
  guitar: (v, t0, _d, hz, vel) => {
    const g = gain(v.ctx), end = decay(g.gain, t0, 0.3 * vel, 0.9)
    const f = lowpass(v.ctx, 3000, 1)
    f.frequency.setValueAtTime(900 + v.bright * 30, t0); f.frequency.exponentialRampToValueAtTime(400, t0 + 0.5)
    chain(v.ctx, v.out, osc(v.ctx, 'sawtooth', hz, t0, end), f, g)
  },
  epiano: (v, t0, dur, hz, vel) => {
    const g = gain(v.ctx), end = adsr(v.ctx, g.gain, t0, dur, 0.003, 0.5, 0.25, 0.3, 0.26 * vel)
    const car = osc(v.ctx, 'sine', hz, t0, end), mod = osc(v.ctx, 'sine', hz * 14, t0, end), mg = gain(v.ctx)
    mg.gain.setValueAtTime(hz * 1.5 * (0.5 + vel), t0); mg.gain.exponentialRampToValueAtTime(hz * 0.05, t0 + 0.35)
    mod.connect(mg); mg.connect(car.frequency)
    chain(v.ctx, v.out, car, g)
  },
  woodbass: (v, t0, _d, hz, vel) => {
    const g = gain(v.ctx), end = decay(g.gain, t0, 0.5 * vel, 0.55)
    chain(v.ctx, v.out, osc(v.ctx, 'triangle', hz, t0, end), lowpass(v.ctx, 450, 0.8), g)
  },
  tapepad: (v, t0, dur, hz, vel) => {
    const g = gain(v.ctx), end = adsr(v.ctx, g.gain, t0, dur, 0.5, 0.3, 0.75, 0.8, 0.15 * vel)
    const f = lowpass(v.ctx, 700 + v.bright * 12)
    for (const dc of [-12, 12]) { const o = osc(v.ctx, 'triangle', hz, t0, end, dc); vibrato(v.ctx, o, t0, end, 0.5 + Math.abs(dc) / 40, 10, 0); chain(v.ctx, f, o) }
    chain(v.ctx, v.out, f, g)
  },
}

function strings(v: VoiceCtx, t0: number, dur: number, hz: number, vel: number, att: number, vib: number) {
  const g = gain(v.ctx), end = adsr(v.ctx, g.gain, t0, dur, att, 0.3, 0.8, 0.7, 0.07 * vel)
  const f = lowpass(v.ctx, 800 + v.bright * 22)
  for (const dc of [-7, 0, 7]) {
    const o = osc(v.ctx, 'sawtooth', hz, t0, end, dc)
    if (vib) vibrato(v.ctx, o, t0, end, vib, 6, 0.4)
    o.connect(f)
  }
  chain(v.ctx, v.out, f, g)
}

// ---- ドラム ----
function nz(v: VoiceCtx, t0: number, len: number, vel: number, type: BiquadFilterType, hz: number, q = 0.7, attack = 0.001) {
  const n = v.ctx.createBufferSource(); n.buffer = noise(v.ctx); n.loop = true
  const f = v.ctx.createBiquadFilter(); f.type = type; f.frequency.value = hz; f.Q.value = q
  const g = gain(v.ctx)
  g.gain.setValueAtTime(0.0001, t0); g.gain.linearRampToValueAtTime(vel, t0 + attack); g.gain.exponentialRampToValueAtTime(0.0001, t0 + len)
  n.start(t0); n.stop(t0 + len + 0.02); chain(v.ctx, v.out, n, f, g)
}
function thump(v: VoiceCtx, t0: number, f0: number, f1: number, len: number, vel: number, type: OscillatorType = 'sine') {
  const o = osc(v.ctx, type, f0, t0, t0 + len + 0.02), g = gain(v.ctx)
  o.frequency.setValueAtTime(f0, t0); o.frequency.exponentialRampToValueAtTime(f1, t0 + len * 0.4)
  decay(g.gain, t0, vel, len); chain(v.ctx, v.out, o, g)
}

type Drum = (v: VoiceCtx, t0: number, vel: number) => void
const kits: Record<string, Record<number, Drum>> = {
  drums8: {
    36: (v, t, x) => thump(v, t, 140, 40, 0.14, 0.7 * x, 'triangle'),
    38: (v, t, x) => nz(v, t, 0.13, 0.35 * x, 'highpass', 900),
    42: (v, t, x) => nz(v, t, 0.035, 0.16 * x, 'highpass', 7500),
    45: (v, t, x) => thump(v, t, 160, 70, 0.2, 0.5 * x, 'square'),
  },
  drumsm: {
    36: (v, t, x) => { thump(v, t, 170, 42, 0.32, 0.9 * x); nz(v, t, 0.02, 0.15 * x, 'highpass', 3000) },
    38: (v, t, x) => { nz(v, t, 0.2, 0.4 * x, 'bandpass', 2200, 0.8); thump(v, t, 220, 150, 0.12, 0.3 * x, 'triangle') },
    42: (v, t, x) => nz(v, t, 0.05, 0.2 * x, 'highpass', 8500),
    45: (v, t, x) => thump(v, t, 150, 80, 0.3, 0.6 * x),
  },
  timp: {
    36: (v, t, x) => { thump(v, t, 95, 62, 0.9, 0.8 * x); nz(v, t, 0.05, 0.1 * x, 'lowpass', 400) },
    38: (v, t, x) => nz(v, t, 0.09, 0.25 * x, 'bandpass', 3200, 1.2),
    42: (v, t, x) => nz(v, t, 0.18, 0.1 * x, 'highpass', 9000, 0.7, 0.05),
    45: (v, t, x) => thump(v, t, 120, 85, 0.7, 0.6 * x),
  },
  brush: {
    36: (v, t, x) => thump(v, t, 105, 52, 0.3, 0.5 * x),
    38: (v, t, x) => nz(v, t, 0.26, 0.2 * x, 'bandpass', 4500, 0.6, 0.02),
    42: (v, t, x) => nz(v, t, 0.07, 0.09 * x, 'highpass', 6500, 0.7, 0.01),
    45: (v, t, x) => thump(v, t, 110, 70, 0.28, 0.38 * x),
  },
}

/** midi がドラム番号(36/38/42/45)のとき、voice の名前のキットで鳴らす */
export function playDrum(v: VoiceCtx, voice: string, t0: number, midi: number, vel: number) {
  const kit = kits[voice] ?? kits.drumsm
  ;(kit[midi] ?? kit[38])(v, t0, vel)
}

export function playTone(v: VoiceCtx, voice: string, t0: number, dur: number, midi: number, vel: number) {
  ;(tones[voice] ?? tones.tri)(v, t0, dur, midiToHz(midi), vel)
}
