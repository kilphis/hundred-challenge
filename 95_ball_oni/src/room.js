// 1部屋 = 1つの Durable Object。試合の正しい状態はここだけが持つ
import { BOT_NAMES, COLORS, COUNTDOWN, MAX_HUMANS, MAX_PLAYERS, RESULT_TIME, TICK } from '../public/shared/defs.js'
import { createGame, step, zoneRadius } from '../public/shared/sim.js'
import { botInput } from '../public/shared/bots.js'

const num = (v, lo, hi) => (Number.isFinite(v) ? Math.min(hi, Math.max(lo, v)) : 0)
const r2 = (v) => Math.round(v * 100) / 100

export class Room {
  constructor() {
    this.clients = new Map()   // socket → { id, name, color, input }
    this.phase = 'lobby'       // lobby → count → play → result → lobby
    this.size = 6              // CPU を含めた人数
    this.nextId = 1
    this.timer = null
    this.game = null
  }

  async fetch() {
    const pair = new WebSocketPair()
    const [client, server] = [pair[0], pair[1]]
    server.accept()
    server.addEventListener('message', (e) => this.onMessage(server, e.data))
    server.addEventListener('close', () => this.leave(server))
    server.addEventListener('error', () => this.leave(server))
    return new Response(null, { status: 101, webSocket: client })
  }

  onMessage(ws, data) {
    if (typeof data !== 'string' || data.length > 400) return
    let m
    try { m = JSON.parse(data) } catch { return }
    if (!m || typeof m !== 'object') return
    const me = this.clients.get(ws)
    if (m.t === 'join') return this.join(ws, m)
    if (!me) return
    if (m.t === 'in') {
      me.input = {
        mx: num(m.mx, -1, 1), mz: num(m.mz, -1, 1), a: num(m.a, -7, 7), h: !!m.h,
        p: num(m.p, 0, 1), k: num(m.k, 0, 1e9), d: num(m.d, 0, 1e9), t: num(m.tr, 0, 1e9),
      }
      return
    }
    if (m.t === 'ping') return this.send(ws, { t: 'pong', at: num(m.at, 0, 1e15) })
    if (me.id !== this.hostId()) return
    if (m.t === 'size' && this.phase === 'lobby') { this.size = Math.round(num(m.n, 2, MAX_PLAYERS)); this.lobby() }
    if (m.t === 'start' && this.phase === 'lobby') this.start()
  }

  join(ws, m) {
    if (this.clients.has(ws)) return
    if (this.clients.size >= MAX_HUMANS) { this.send(ws, { t: 'full' }); ws.close(1000, 'full'); return }
    const used = new Set([...this.clients.values()].map((c) => c.color))
    const me = {
      id: `p${this.nextId++}`,
      name: String(m.name ?? '').replace(/[\u0000-\u001f]/g, '').trim().slice(0, 10) || 'ななし',
      color: COLORS.find((c) => !used.has(c)),
      input: null,
    }
    this.clients.set(ws, me)
    this.send(ws, { t: 'hello', id: me.id })
    if (this.game) this.send(ws, { t: 'roster', players: this.roster() })
    this.lobby()
  }

  leave(ws) {
    const me = this.clients.get(ws)
    if (!me) return
    this.clients.delete(ws)
    const p = this.game?.players.find((q) => q.id === me.id)
    if (p) p.lives = 0
    if (!this.clients.size) return this.reset()
    this.lobby()
  }

  reset() {
    clearInterval(this.timer)
    this.timer = null; this.game = null; this.phase = 'lobby'
  }

  hostId() { return this.clients.values().next().value?.id }
  send(ws, msg) { try { ws.send(JSON.stringify(msg)) } catch { this.leave(ws) } }
  broadcast(msg) {
    const text = JSON.stringify(msg)
    for (const ws of [...this.clients.keys()]) {
      try { ws.send(text) } catch { this.leave(ws) }
    }
  }

  lobby() {
    this.broadcast({
      t: 'lobby', phase: this.phase, host: this.hostId(), size: this.size,
      members: [...this.clients.values()].map(({ id, name, color }) => ({ id, name, color })),
    })
  }

  roster() {
    return this.game.players.map(({ id, name, color, bot }) => ({ id, name, color, bot }))
  }

  start() {
    const members = [...this.clients.values()].map(({ id, name, color }) => ({ id, name, color }))
    const used = new Set(members.map((m) => m.color))
    const free = COLORS.filter((c) => !used.has(c))
    const bots = Math.max(0, this.size - members.length)
    for (let i = 0; i < bots; i++) members.push({ id: `b${i}`, name: BOT_NAMES[i % BOT_NAMES.length], color: free[i], bot: true })
    for (const c of this.clients.values()) c.input = null
    this.game = createGame(members)
    this.memos = new Map()
    this.phase = 'count'
    this.wait = COUNTDOWN
    this.events = []
    this.broadcast({ t: 'roster', players: this.roster() })
    this.lobby()
    this.last = Date.now()
    this.carry = 0
    this.timer = setInterval(() => this.tick(), TICK * 1000)
  }

  tick() {
    const now = Date.now()
    this.carry = Math.min(0.25, this.carry + (now - this.last) / 1000)
    this.last = now
    let moved = false
    while (this.carry >= TICK) { this.carry -= TICK; this.advance(); moved = true }
    if (moved && this.game) this.snapshot()
  }

  advance() {
    if (!this.game) return
    if (this.phase === 'count') {
      this.wait -= TICK
      if (this.wait <= 0) { this.phase = 'play'; this.lobby() }
    } else if (this.phase === 'play') {
      const inputs = new Map()
      for (const c of this.clients.values()) if (c.input) inputs.set(c.id, c.input)
      for (const p of this.game.players) {
        if (!p.bot || p.lives <= 0) continue
        if (!this.memos.has(p.id)) this.memos.set(p.id, {})
        inputs.set(p.id, botInput(this.game, p, this.memos.get(p.id), TICK))
      }
      this.events.push(...step(this.game, inputs, TICK))
      if (this.game.over) { this.phase = 'result'; this.wait = RESULT_TIME; this.lobby() }
    } else if (this.phase === 'result') {
      this.wait -= TICK
      if (this.wait <= 0) { this.reset(); this.lobby() }
    }
  }

  snapshot() {
    const g = this.game
    this.broadcast({
      t: 's', phase: this.phase, wait: r2(this.wait ?? 0), time: r2(g.time), zone: r2(zoneRadius(g.time)), winner: g.winner,
      p: g.players.map((p) => [r2(p.x), r2(p.z), r2(p.vx), r2(p.vz), r2(p.a), p.lives, r2(p.inv), r2(p.dash), p.ball, p.charging ? 1 : 0, r2(p.trap), r2(p.dashCd)]),
      b: g.balls.map((b) => [r2(b.x), r2(b.z), r2(b.vx), r2(b.vz), b.holder === null ? 0 : 1]),
      ev: this.events.splice(0),
    })
  }
}
