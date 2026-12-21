import { flatten, makeBus, scheduleEvent, setMute, type Bus, type Ev } from './engine'
import type { Song, TrackId } from './types'

export interface PlayOpts { from: number; lo: number; hi: number; loop: boolean; only?: TrackId }
interface Live { style: number; bright: number; tempo: number; muted: Record<string, boolean> }

/** 先読みスケジューラ。曲の拍位置 ↔ AudioContext の時刻を、再生を始めた1点で結ぶ */
export class Player {
  ctx: AudioContext | null = null
  private master: GainNode | null = null
  private bus: Bus | null = null
  private session: GainNode | null = null
  private timer = 0
  private song: Song | null = null
  private opts: PlayOpts = { from: 0, lo: 0, hi: 64, loop: true }
  private live: Live = { style: 0, bright: 60, tempo: 120, muted: {} }
  private list: Ev[] = []
  private idx = 0
  private t0 = 0 // from の拍にあたる ctx 時刻
  private iterEnd = 0 // いま積んでいる周回の終わりの ctx 時刻
  private spb = 0.5
  playing = false
  onStop: () => void = () => {}

  volume = 0.8
  setVolume(v: number) { this.volume = v; if (this.master) this.master.gain.value = v * v }

  private ensure() {
    if (!this.ctx) {
      this.ctx = new AudioContext()
      this.master = this.ctx.createGain()
      this.master.gain.value = this.volume * this.volume
      this.master.connect(this.ctx.destination)
    }
    if (this.ctx.state === 'suspended') void this.ctx.resume()
    return this.ctx
  }

  setLive(l: Live) {
    this.live = l
    if (this.bus) for (const id of ['m', 'b', 'd', 'a', 'p'] as TrackId[]) setMute(this.bus, id, !!l.muted[id])
  }

  start(song: Song, opts: PlayOpts) {
    this.halt()
    const ctx = this.ensure()
    this.song = song
    this.opts = opts
    this.spb = 60 / this.live.tempo
    this.session = ctx.createGain()
    this.session.connect(this.master!)
    this.bus = makeBus(ctx, this.session, this.live.muted)
    this.t0 = ctx.currentTime + 0.05
    this.begin(opts.from, this.t0)
    this.playing = true
    this.pump()
    this.timer = window.setInterval(() => this.pump(), 25)
  }

  /** 音を1つだけ試し鳴らし(ノートを置いたとき) */
  audition(midi: number) {
    const ctx = this.ensure()
    const bus = makeBus(ctx, this.master!, {})
    const spb = 60 / this.live.tempo
    scheduleEvent(ctx, bus, this.live.style, this.live.bright, { track: 'm', t: 0, dur: 0.75, midi, vel: 0.9 }, ctx.currentTime + 0.01, spb)
  }

  /** 位置を保ったまま設定(テンポ・曲の中身)を反映し直す */
  restart(song: Song) {
    if (!this.playing) { this.song = song; return }
    this.start(song, { ...this.opts, from: this.beat() })
  }

  private begin(from: number, at: number) {
    const { lo, hi, only } = this.opts
    const base = flatten(this.song!, only)
    const first = from > lo + 1e-6
    // 途中から始めるときは、すでに鳴っているはずの長い音(パッドなど)の残りも鳴らす
    this.list = base
      .filter((e) => e.t >= from - 1e-6 ? e.t < hi : first && e.t < from && e.t + e.dur > from + 0.1 && e.track !== 'd' && e.t >= lo)
      .map((e) => (e.t < from ? { ...e, dur: e.t + e.dur - from, t: from } : e))
    this.idx = 0
    this.iterFrom = from
    this.iterStart = at
    this.iterEnd = at + (hi - from) * this.spb
  }
  private iterFrom = 0
  private iterStart = 0

  private pump() {
    const ctx = this.ctx!
    const horizon = ctx.currentTime + 0.2
    for (;;) {
      if (this.idx >= this.list.length) {
        if (!this.opts.loop) {
          if (ctx.currentTime > this.iterEnd + 0.4) this.stop()
          return
        }
        if (this.iterEnd > horizon) return
        this.begin(this.opts.lo, this.iterEnd)
        continue
      }
      const ev = this.list[this.idx]
      const when = this.iterStart + (ev.t - this.iterFrom) * this.spb
      if (when > horizon) return
      this.idx++
      if (when < ctx.currentTime - 0.05) continue
      scheduleEvent(ctx, this.bus!, this.live.style, this.live.bright, ev, Math.max(when, ctx.currentTime), this.spb)
    }
  }

  /** いまの拍位置(曲の頭から) */
  beat(): number {
    if (!this.ctx || !this.playing) return this.opts.from
    const { lo, hi, from, loop } = this.opts
    const e = Math.max(0, (this.ctx.currentTime - this.t0) / this.spb)
    const first = hi - from
    if (e < first) return from + e
    if (!loop) return hi
    return lo + ((e - first) % (hi - lo))
  }

  private halt() {
    clearInterval(this.timer)
    if (this.session && this.ctx) {
      const s = this.session, now = this.ctx.currentTime
      s.gain.setValueAtTime(s.gain.value, now)
      s.gain.linearRampToValueAtTime(0, now + 0.04)
      setTimeout(() => s.disconnect(), 200)
    }
    this.session = null; this.bus = null
  }
  /** 止める。位置は止めた拍に残す */
  stop() {
    if (!this.playing) return
    this.opts = { ...this.opts, from: this.beat() }
    this.playing = false
    this.halt()
    this.onStop()
  }
  /** 止めて頭(範囲の先頭)に戻す */
  rewind(to?: number) { this.stop(); this.opts = { ...this.opts, from: to ?? this.opts.lo } }
}
