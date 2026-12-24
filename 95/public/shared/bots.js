// CPU の操作。人間と同じ形の入力を作るだけ(ルールには手を出さない)
import { BALL, PLAYER } from './defs.js'

const dist = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
const nearest = (from, list) => list.reduce((best, o) => (!best || dist(from, o) < dist(from, best) ? o : best), null)

export function botInput(state, p, memo, dt, random = Math.random) {
  memo.k ??= 0; memo.d ??= 0; memo.t ??= 0
  memo.think = (memo.think ?? 0) - dt
  const input = { mx: 0, mz: 0, a: p.a, h: false, p: memo.power ?? 0, k: memo.k, d: memo.d, t: memo.t }
  const enemy = nearest(p, state.players.filter((q) => q !== p && q.lives > 0))
  if (!enemy) return input

  // 自分に向かってくる速い球に反応する
  const danger = state.balls.find((b) => {
    const speed = Math.hypot(b.vx, b.vz)
    if (speed < BALL.live || b.kicker === p.id || dist(p, b) > 6) return false
    return ((p.x - b.x) * b.vx + (p.z - b.z) * b.vz) / (dist(p, b) * speed || 1) > 0.95
  })
  if (danger && memo.seen !== danger) {
    memo.seen = danger
    const roll = random()
    if (roll < 0.25 && p.ball < 0) memo.wantTrap = true
    else if (roll < 0.6) memo.wantDash = random() < 0.5 ? 1 : -1
  }
  if (!danger) { memo.seen = null; memo.wantTrap = false; memo.wantDash = 0 }
  if (danger && memo.wantTrap) {
    input.a = Math.atan2(danger.x - p.x, danger.z - p.z)
    if (dist(p, danger) < PLAYER.trapReach + 1.2) { input.t = ++memo.t; memo.wantTrap = false }
    return input
  }
  if (danger && memo.wantDash) {
    const speed = Math.hypot(danger.vx, danger.vz)
    input.mx = (-danger.vz / speed) * memo.wantDash; input.mz = (danger.vx / speed) * memo.wantDash
    if (dist(p, danger) < 3.5) { input.d = ++memo.d; memo.wantDash = 0 }
    return input
  }

  if (p.ball >= 0) {
    // 狙って溜めて蹴る。相手の移動を少し先読みして、わざと少し外す
    memo.hold = (memo.hold ?? 0.9 + random() * 1.4) - dt
    memo.error ??= (random() - 0.5) * 0.5
    const lead = dist(p, enemy) / 20
    input.a = Math.atan2(enemy.x + enemy.vx * lead - p.x, enemy.z + enemy.vz * lead - p.z) + memo.error
    input.h = true
    const far = dist(p, enemy)
    if (far > 7) { input.mx = (enemy.x - p.x) / far; input.mz = (enemy.z - p.z) / far }
    if (memo.hold <= 0 && far < 16) {
      memo.power = 0.3 + random() * 0.7
      input.p = memo.power; input.k = ++memo.k; input.h = false
      memo.hold = undefined; memo.error = undefined
    }
    return input
  }

  const free = state.balls.filter((b) => b.holder === null && Math.hypot(b.vx, b.vz) < BALL.live)
  const target = nearest(p, free)
  let tx = target?.x, tz = target?.z
  if (!target) { // 球が無ければ離れる
    tx = p.x * 2 - enemy.x; tz = p.z * 2 - enemy.z
  }
  const d = Math.hypot(tx - p.x, tz - p.z) || 1
  input.mx = (tx - p.x) / d; input.mz = (tz - p.z) / d
  input.a = Math.atan2(input.mx, input.mz)
  return input
}
