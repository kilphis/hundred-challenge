// 選手と球の見た目と動き。モデルの骨は使わず、体全体の傾きと弾みで表す
import { pc, canvasTexture, fitModel, material, shape } from './scene.js'
import { BALL, COLORS } from './shared/defs.js'
import { paintKit } from './pose.js'

const KITS = ['player_br', 'player_fr', 'player_pt', 'player_ar']
export const MODEL_NAMES = [...KITS, 'player', 'ball']

function standIn(body, hex) {
  const shirt = material(hex), skin = material('#f2c29b'), dark = material('#2d3250')
  shape(body, 'capsule', shirt, [0, 0.95, 0], [0.62, 0.45, 0.45])
  shape(body, 'sphere', skin, [0, 1.6, 0], [0.62, 0.62, 0.62])
  shape(body, 'sphere', dark, [0, 1.76, -0.05], [0.66, 0.45, 0.66])
  for (const x of [-0.11, 0.11]) shape(body, 'sphere', dark, [x, 1.62, 0.29], [0.08, 0.1, 0.06], false)
  return [-0.18, 0.18].map((x) => {
    const hip = new pc.Entity()
    hip.setLocalPosition(x, 0.62, 0)
    body.addChild(hip)
    shape(hip, 'box', dark, [0, -0.3, 0], [0.2, 0.6, 0.22])
    return hip
  })
}

export function createPlayer(app, info, models, mine) {
  const root = new pc.Entity(), body = new pc.Entity()
  app.root.addChild(root)
  root.addChild(body)
  const ringMat = material(info.color, { emissive: 0.6, opacity: 0.75 })
  const ring = shape(root, 'cylinder', ringMat, [0, 0.02, 0], [1.5, 0.02, 1.5], false)
  if (mine) shape(root, 'cone', material('#ffffff', { emissive: 1 }), [0, 0.1, 1.05], [0.4, 0.5, 0.1], false).setLocalEulerAngles(90, 0, 0)
  const trap = shape(root, 'cylinder', material('#ffffff', { opacity: 0.45, emissive: 1 }), [0, 0.05, 0.7], [1.7, 0.02, 1.7], false)

  // 色ごとのモデルが無ければ、共通の player を全員に使う(見分けは足元の色と名前)
  const kit = models[KITS[Math.max(0, COLORS.indexOf(info.color)) % KITS.length]]
  const asset = kit ?? models.player
  let legs = []
  if (asset) {
    const { holder } = fitModel(asset, 2.4)
    if (!kit) paintKit(app, holder, info.color)
    body.addChild(holder)
  } else legs = standIn(body, info.color)

  let phase = 0, kickT = 0, fallT = 0
  return {
    root,
    kick() { kickT = 0.25 },
    update(s, dt) {
      const speed = Math.hypot(s.vx, s.vz)
      phase += dt * speed * 2.4
      kickT = Math.max(0, kickT - dt)
      fallT = s.lives > 0 ? 0 : fallT + dt
      root.enabled = fallT < 1.4
      root.setPosition(s.x, 0, s.z)
      root.setEulerAngles(0, (s.a * 180) / Math.PI, 0)
      body.enabled = s.inv <= 0 || s.lives <= 0 || Math.floor(s.inv * 14) % 2 === 0
      let pitch = Math.min(speed, 7) * 1.6, bob = Math.abs(Math.sin(phase)) * 0.14 * Math.min(1, speed / 4)
      if (s.charging) pitch = -12
      if (kickT > 0) pitch = 26 * Math.sin((kickT / 0.25) * Math.PI)
      if (s.dash > 0) { pitch = 48; bob = 0.15 }
      if (fallT > 0) { pitch = -90 * Math.min(1, fallT * 4); bob = 0.2 }
      body.setLocalPosition(0, bob, 0)
      body.setLocalEulerAngles(pitch, 0, Math.sin(phase) * 7 * Math.min(1, speed / 4))
      legs.forEach((leg, i) => {
        const swing = Math.sin(phase + i * Math.PI) * 45 * Math.min(1, speed / 4)
        leg.setLocalEulerAngles(kickT > 0 && i ? -70 : swing, 0, 0)
      })
      ring.enabled = s.lives > 0
      trap.enabled = s.trap > 0
    },
    destroy() { root.destroy() },
  }
}

let ballSkin = null
function ballTexture(app) {
  return (ballSkin ??= canvasTexture(app, 512, 256, (g, w, h) => {
    g.fillStyle = '#fbfbfb'; g.fillRect(0, 0, w, h)
    g.fillStyle = '#20242c'
    for (const [row, y] of [55, 128, 201].entries()) {
      for (let i = 0; i < 6; i++) {
        const x = ((i + (row % 2) * 0.5 + 0.25) / 6) * w
        g.beginPath()
        for (let k = 0; k < 5; k++) g.lineTo(x + Math.cos(k * 1.2566 - 1.57) * 26, y + Math.sin(k * 1.2566 - 1.57) * 26)
        g.fill()
      }
    }
  }))
}

export function createBall(app, models) {
  const root = new pc.Entity(), spin = new pc.Entity()
  app.root.addChild(root)
  root.addChild(spin)
  if (models.ball) {
    const { holder } = fitModel(models.ball, BALL.r * 2)
    holder.setLocalPosition(0, -BALL.r, 0) // 回す中心を球の中心にする
    spin.addChild(holder)
  } else shape(spin, 'sphere', material('#fff', { map: ballTexture(app) }), [0, 0, 0], [BALL.r * 2, BALL.r * 2, BALL.r * 2])
  const hot = shape(root, 'cylinder', material('#ff2d20', { emissive: 1, opacity: 0.7 }), [0, -BALL.r + 0.04, 0], [1.3, 0.01, 1.3], false)
  const axis = new pc.Vec3(), turn = new pc.Quat()
  let hop = 0
  return {
    update(b, dt) {
      const speed = Math.hypot(b.vx, b.vz)
      hop += dt * speed * 0.9
      const y = b.held ? BALL.r : BALL.r + Math.abs(Math.sin(hop)) * Math.max(0, speed - BALL.live) * 0.03
      root.setPosition(b.x, y, b.z)
      hot.enabled = !b.held && speed >= BALL.live
      hot.setLocalPosition(0, 0.04 - y, 0)
      if (speed > 0.2) {
        axis.set(b.vz, 0, -b.vx).normalize()
        turn.setFromAxisAngle(axis, ((speed * dt) / BALL.r) * 57.3)
        spin.setRotation(turn.mul(spin.getRotation()))
      }
    },
    destroy() { root.destroy() },
  }
}
