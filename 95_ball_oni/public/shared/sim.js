// ルール本体。サーバー(正)と画面(自分の動きの先読み)で同じものを使う
import { BALL, FIELD, PLAYER, ZONE, ballCount } from './defs.js'

const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v))

export function zoneRadius(time) {
  const u = clamp((time - ZONE.from) / (ZONE.to - ZONE.from), 0, 1)
  return ZONE.start + (ZONE.end - ZONE.start) * u
}

/** 円とコートの内側に押し戻す。押し戻した向き(法線)を返す */
function confine(o, r, zone) {
  let nx = 0, nz = 0
  const d = Math.hypot(o.x, o.z), max = zone - r
  if (d > max) { nx = -o.x / d; nz = -o.z / d; o.x *= max / d; o.z *= max / d }
  if (Math.abs(o.x) > FIELD.hw - r) { nx = -Math.sign(o.x); nz = 0; o.x = Math.sign(o.x) * (FIELD.hw - r) }
  if (Math.abs(o.z) > FIELD.hh - r) { nz = -Math.sign(o.z); nx = 0; o.z = Math.sign(o.z) * (FIELD.hh - r) }
  return nx || nz ? [nx, nz] : null
}

export function createGame(members) {
  const n = members.length
  const players = members.map((m, i) => {
    const t = (i / n) * Math.PI * 2
    const x = Math.sin(t) * 14, z = Math.cos(t) * 9
    return {
      id: m.id, name: m.name, bot: !!m.bot, color: m.color,
      x, z, vx: 0, vz: 0, a: Math.atan2(-x, -z), lives: PLAYER.lives,
      inv: 0, dash: 0, dashCd: 0, dashX: 0, dashZ: 0, trap: 0, trapCd: 0,
      ball: -1, charging: false, seen: { k: 0, d: 0, t: 0 },
    }
  })
  const balls = Array.from({ length: ballCount(n) }, (_, i) => {
    const t = (i / ballCount(n)) * Math.PI * 2 + 0.3
    return { x: Math.sin(t) * 5, z: Math.cos(t) * 3.5, vx: 0, vz: 0, holder: null, kicker: null }
  })
  return { time: 0, players, balls, winner: null, over: false }
}

/** 移動だけ。画面側の先読みからも呼ぶ */
export function movePlayer(p, input, dt, zone) {
  const len = Math.hypot(input.mx, input.mz)
  const k = len > 1 ? 1 / len : 1
  const speed = PLAYER.speed * (input.h && p.ball >= 0 ? PLAYER.chargeSlow : 1)
  if (p.dash > 0) {
    p.vx = p.dashX * PLAYER.dashSpeed; p.vz = p.dashZ * PLAYER.dashSpeed
  } else {
    const step = PLAYER.accel * dt
    p.vx += clamp(input.mx * k * speed - p.vx, -step, step)
    p.vz += clamp(input.mz * k * speed - p.vz, -step, step)
  }
  p.x += p.vx * dt; p.z += p.vz * dt
  p.a = input.a
  confine(p, PLAYER.r, zone)
}

function act(state, p, input, events) {
  const { k, d, t } = input
  if (d !== p.seen.d) {
    p.seen.d = d
    if (p.dashCd <= 0) {
      const len = Math.hypot(input.mx, input.mz)
      p.dashX = len ? input.mx / len : Math.sin(p.a)
      p.dashZ = len ? input.mz / len : Math.cos(p.a)
      p.dash = PLAYER.dashTime; p.dashCd = PLAYER.dashCd
      events.push({ e: 'dash', id: p.id })
    }
  }
  if (t !== p.seen.t) {
    p.seen.t = t
    if (p.trapCd <= 0 && p.ball < 0) { p.trap = PLAYER.trapTime; p.trapCd = PLAYER.trapCd }
  }
  if (k !== p.seen.k) {
    p.seen.k = k
    if (p.ball >= 0) {
      const b = state.balls[p.ball]
      const speed = BALL.kickMin + (BALL.kickMax - BALL.kickMin) * clamp(input.p, 0, 1)
      const dx = Math.sin(input.a), dz = Math.cos(input.a)
      b.x = p.x + dx * (PLAYER.r + BALL.r); b.z = p.z + dz * (PLAYER.r + BALL.r)
      b.vx = dx * speed; b.vz = dz * speed
      b.holder = null; b.kicker = p.id
      p.ball = -1
      events.push({ e: 'kick', id: p.id, power: input.p })
    }
  }
}

function hurt(state, p, ball, events) {
  p.lives -= 1
  p.inv = PLAYER.hurtInv
  const speed = Math.hypot(ball.vx, ball.vz) || 1
  p.vx = (ball.vx / speed) * PLAYER.knock; p.vz = (ball.vz / speed) * PLAYER.knock
  if (p.ball >= 0) { state.balls[p.ball].holder = null; p.ball = -1 }
  events.push({ e: 'hit', id: p.id, by: ball.kicker })
  if (p.lives <= 0) events.push({ e: 'out', id: p.id, by: ball.kicker })
}

function moveBall(state, b, i, dt, zone, events) {
  if (b.holder !== null) return
  let speed = Math.hypot(b.vx, b.vz)
  if (speed > 0) {
    const next = Math.max(0, speed - (speed * BALL.drag + BALL.roll) * dt)
    b.vx *= next / speed; b.vz *= next / speed; speed = next
  }
  b.x += b.vx * dt; b.z += b.vz * dt
  const n = confine(b, BALL.r, zone)
  if (n) {
    const dot = b.vx * n[0] + b.vz * n[1]
    if (dot < 0) { b.vx = (b.vx - 2 * dot * n[0]) * BALL.bounce; b.vz = (b.vz - 2 * dot * n[1]) * BALL.bounce }
  }
  if (speed < BALL.live) b.kicker = null
  for (const p of state.players) {
    if (p.lives <= 0 || p.id === b.kicker) continue
    const dx = b.x - p.x, dz = b.z - p.z, dist = Math.hypot(dx, dz)
    const trapping = p.trap > 0 && p.ball < 0 && dist < PLAYER.trapReach &&
      (dx * Math.sin(p.a) + dz * Math.cos(p.a)) / (dist || 1) > PLAYER.trapCone
    const near = speed < BALL.live && p.ball < 0 && p.inv <= 0 && dist < BALL.pickup
    if (trapping || near) {
      b.holder = p.id; b.kicker = null; b.vx = b.vz = 0; p.ball = i; p.trap = 0
      events.push({ e: trapping ? 'trap' : 'pick', id: p.id })
      return
    }
    if (speed >= BALL.live && dist < PLAYER.r + BALL.r && p.inv <= 0 && p.dash <= 0) {
      hurt(state, p, b, events)
      b.vx *= -0.25; b.vz *= -0.25; b.kicker = null
      return
    }
  }
}

export function step(state, inputs, dt) {
  const events = []
  if (state.over) return events
  state.time += dt
  const zone = zoneRadius(state.time)
  const alive = state.players.filter((p) => p.lives > 0)
  for (const p of alive) {
    const input = inputs.get(p.id) ?? { mx: 0, mz: 0, a: p.a, h: false, p: 0, ...p.seen }
    for (const key of ['inv', 'dash', 'dashCd', 'trap', 'trapCd']) p[key] = Math.max(0, p[key] - dt)
    p.charging = !!input.h && p.ball >= 0
    act(state, p, input, events)
    movePlayer(p, input, dt, zone)
  }
  // 重なった選手を離す
  for (let i = 0; i < alive.length; i++) {
    for (let j = i + 1; j < alive.length; j++) {
      const a = alive[i], b = alive[j]
      const dx = b.x - a.x, dz = b.z - a.z, d = Math.hypot(dx, dz) || 0.001, push = (PLAYER.r * 2 - d) / 2
      if (push > 0) {
        a.x -= (dx / d) * push; a.z -= (dz / d) * push; b.x += (dx / d) * push; b.z += (dz / d) * push
      }
    }
  }
  // 速い球がすり抜けないように2回に分けて進める
  for (let s = 0; s < 2; s++) state.balls.forEach((b, i) => moveBall(state, b, i, dt / 2, zone, events))
  for (const b of state.balls) {
    if (b.holder === null) continue
    const p = state.players.find((q) => q.id === b.holder)
    if (!p || p.lives <= 0 || state.balls[p.ball] !== b) { b.holder = null; continue }
    b.x = p.x + Math.sin(p.a) * (PLAYER.r + 0.2); b.z = p.z + Math.cos(p.a) * (PLAYER.r + 0.2)
  }
  const left = state.players.filter((p) => p.lives > 0)
  if (left.length <= 1) { state.over = true; state.winner = left[0]?.id ?? null }
  return events
}
