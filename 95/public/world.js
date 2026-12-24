// サーバーの状態を画面の動きにする(他の人は少し遅らせて補間、自分は先読み)
import { createBall, createPlayer } from './actors.js'
import { movePlayer } from './shared/sim.js'
import { PLAYER } from './shared/defs.js'

const DELAY = 80 // 補間のための遅れ(ミリ秒)
const P = (a) => ({ x: a[0], z: a[1], vx: a[2], vz: a[3], a: a[4], lives: a[5], inv: a[6], dash: a[7], ball: a[8], charging: !!a[9], trap: a[10], dashCd: a[11] })
const B = (a) => ({ x: a[0], z: a[1], vx: a[2], vz: a[3], held: !!a[4] })
const lerp = (a, b, u) => a + (b - a) * u

export function createWorld(scene, models) {
  let roster = [], actors = [], balls = [], snaps = [], me = null, pred = null

  const clear = () => {
    for (const o of [...actors, ...balls]) o.destroy()
    actors = []; balls = []; snaps = []; pred = null
  }

  return {
    get roster() { return roster },
    get latest() { return snaps.at(-1) },
    get mine() { return pred },
    clear,
    start(players, myId) {
      clear()
      roster = players
      me = players.findIndex((p) => p.id === myId)
      actors = players.map((p, i) => createPlayer(scene.app, p, models, i === me))
    },
    push(snap) {
      snap.at = performance.now()
      snaps.push(snap)
      if (snaps.length > 20) snaps.shift()
      while (balls.length < snap.b.length) balls.push(createBall(scene.app, models))
    },
    kick(id) { actors[roster.findIndex((p) => p.id === id)]?.kick() },

    /** 1フレーム進め、画面に出した状態を返す */
    frame(dt, input, rtt) {
      const last = snaps.at(-1)
      if (!last || !actors.length) return null
      const t = performance.now() - DELAY
      let i = snaps.length - 1
      while (i > 0 && snaps[i].at > t) i--
      const a = snaps[i], b = snaps[i + 1] ?? a
      const u = b === a ? 0 : Math.min(1, Math.max(0, (t - a.at) / (b.at - a.at)))

      const players = last.p.map((raw, n) => {
        const now = P(raw), from = P(a.p[n]), to = P(b.p[n])
        const turn = Math.atan2(Math.sin(to.a - from.a), Math.cos(to.a - from.a))
        return { ...now, x: lerp(from.x, to.x, u), z: lerp(from.z, to.z, u), a: from.a + turn * u }
      })

      const server = me >= 0 ? P(last.p[me]) : null
      if (server && server.lives > 0 && last.phase === 'play') {
        pred ??= { ...server, dashX: 0, dashZ: 0, d: input.d }
        if (input.d !== pred.d) {
          pred.d = input.d
          if (server.dashCd <= 0) {
            const len = Math.hypot(input.mx, input.mz)
            pred.dashX = len ? input.mx / len : Math.sin(input.a)
            pred.dashZ = len ? input.mz / len : Math.cos(input.a)
            pred.dash = PLAYER.dashTime
          }
        }
        if (server.inv > pred.inv + 0.3) { pred.vx = server.vx; pred.vz = server.vz } // 当たって押された
        pred.ball = server.ball; pred.inv = server.inv
        pred.dash = Math.max(0, pred.dash - dt)
        movePlayer(pred, input, dt, last.zone)
        const ahead = (rtt + performance.now() - last.at) / 1000
        const tx = server.x + server.vx * Math.min(0.15, ahead), tz = server.z + server.vz * Math.min(0.15, ahead)
        const gap = Math.hypot(tx - pred.x, tz - pred.z), pull = gap > 2.5 ? 1 : Math.min(1, dt * 5)
        pred.x += (tx - pred.x) * pull; pred.z += (tz - pred.z) * pull
        players[me] = { ...players[me], x: pred.x, z: pred.z, vx: pred.vx, vz: pred.vz, a: pred.a, dash: pred.dash, charging: input.h && server.ball >= 0 }
      } else pred = null

      players.forEach((s, n) => actors[n].update(s, dt))
      const shown = last.b.map((raw, n) => {
        const now = B(raw), from = B(a.b[n]), to = B(b.b[n])
        return { ...now, x: lerp(from.x, to.x, u), z: lerp(from.z, to.z, u) }
      })
      players.forEach((p) => {
        if (p.ball >= 0 && p.lives > 0 && shown[p.ball]) {
          const r = PLAYER.r + 0.2
          Object.assign(shown[p.ball], { x: p.x + Math.sin(p.a) * r, z: p.z + Math.cos(p.a) * r, vx: p.vx, vz: p.vz, held: true })
        }
      })
      shown.forEach((s, n) => balls[n].update(s, dt))
      return { players, me, snap: last }
    },
  }
}
