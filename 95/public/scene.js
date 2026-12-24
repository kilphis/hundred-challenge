// PlayCanvas の場面: カメラ・光・ピッチ・ゴール・観客席・狭くなる円
import * as pc from './vendor/playcanvas.mjs'
import { FIELD } from './shared/defs.js'
import { trimStadium } from './pose.js'

export { pc }

export const color = (hex) => new pc.Color().fromString(hex)

export function material(hex, { emissive = 0, opacity = 1, map = null } = {}) {
  const m = new pc.StandardMaterial()
  m.diffuse = map ? pc.Color.WHITE : color(hex)
  if (map) m.diffuseMap = map
  if (emissive) { m.emissive = color(hex); m.emissiveIntensity = emissive }
  if (opacity < 1) { m.opacity = opacity; m.blendType = pc.BLEND_NORMAL; m.depthWrite = false }
  m.update()
  return m
}

export function shape(parent, type, mat, pos = [0, 0, 0], scale = [1, 1, 1], shadow = true) {
  const e = new pc.Entity()
  e.addComponent('render', { type, material: mat, castShadows: shadow })
  e.setLocalPosition(...pos)
  e.setLocalScale(...scale)
  parent.addChild(e)
  return e
}

export function canvasTexture(app, w, h, draw) {
  const c = document.createElement('canvas')
  c.width = w; c.height = h
  draw(c.getContext('2d'), w, h)
  const t = new pc.Texture(app.graphicsDevice, { width: w, height: h, format: pc.PIXELFORMAT_SRGBA8, anisotropy: 8 })
  t.setSource(c)
  return t
}

function pitchTexture(app) {
  const W = (FIELD.hw + 3) * 2, H = (FIELD.hh + 3) * 2, px = 28
  return canvasTexture(app, W * px, H * px, (g, w, h) => {
    for (let i = 0; i * 4 < W; i++) {
      g.fillStyle = i % 2 ? '#4fae54' : '#58bd5d'
      g.fillRect(i * 4 * px, 0, 4 * px, h)
    }
    g.strokeStyle = '#ffffffdd'; g.lineWidth = 0.16 * px
    const x0 = 3 * px, y0 = 3 * px, fw = FIELD.hw * 2 * px, fh = FIELD.hh * 2 * px
    g.strokeRect(x0, y0, fw, fh)
    g.beginPath(); g.moveTo(w / 2, y0); g.lineTo(w / 2, y0 + fh); g.stroke()
    g.beginPath(); g.arc(w / 2, h / 2, 4 * px, 0, Math.PI * 2); g.stroke()
    for (const [x, dir] of [[x0, 1], [x0 + fw, -1]]) {
      g.strokeRect(x, h / 2 - 7 * px, dir * 6 * px, 14 * px)
      g.strokeRect(x, h / 2 - 3.5 * px, dir * 2.2 * px, 7 * px)
    }
  })
}

/** glb を読む。無ければ null(仮の形で遊べる) */
export async function loadModel(app, name) {
  const url = `models/${name}.glb`
  // 無いファイルを読ませると PlayCanvas が何度も取り直して待たされるので、先に確かめる
  const found = await fetch(url, { method: 'HEAD' }).then((r) => r.ok, () => false)
  if (!found) return null
  return new Promise((resolve) => {
    app.assets.loadFromUrl(url, 'container', (err, asset) => resolve(err ? null : asset))
  })
}

/** モデルを置いて、大きさをそろえ、足元を y=0 の中央に合わせる */
export function fitModel(asset, size, axis = 'y') {
  const holder = new pc.Entity()
  const model = asset.resource.instantiateRenderEntity()
  holder.addChild(model)
  const box = new pc.BoundingBox()
  let first = true
  for (const r of model.findComponents('render')) {
    for (const mi of r.meshInstances) {
      if (first) box.copy(mi.aabb)
      else box.add(mi.aabb)
      first = false
    }
  }
  const s = size / (box.halfExtents[axis] * 2)
  const p = model.getLocalPosition(), k = model.getLocalScale()
  model.setLocalScale(k.x * s, k.y * s, k.z * s)
  model.setLocalPosition((p.x - box.center.x) * s, (p.y - box.center.y + box.halfExtents.y) * s, (p.z - box.center.z) * s)
  return { holder, model, box, s }
}

function goal(app, asset, side) {
  const root = new pc.Entity()
  app.root.addChild(root)
  if (asset) {
    const { holder, box } = fitModel(asset, 3.2)
    if (box.halfExtents.x < box.halfExtents.z) holder.setLocalEulerAngles(0, 90, 0)
    root.addChild(holder)
  } else {
    const white = material('#ffffff')
    for (const x of [-3.5, 3.5]) shape(root, 'cylinder', white, [x, 1.3, 0], [0.18, 2.6, 0.18])
    shape(root, 'box', white, [0, 2.6, 0], [7.18, 0.18, 0.18])
  }
  root.setPosition(side * (FIELD.hw + 1), 0, 0)
  root.setEulerAngles(0, side > 0 ? -90 : 90, 0)
}

function stands(app) {
  const concrete = material('#c9cfdb'), seats = ['#ff6b6b', '#4dabf7', '#ffd43b', '#ffffff'].map((c) => material(c))
  let n = 7
  const rnd = () => (n = (n * 16807) % 2147483647) / 2147483647
  const side = (len, x, z, yaw) => {
    const g = new pc.Entity()
    app.root.addChild(g)
    g.setPosition(x, 0, z); g.setEulerAngles(0, yaw, 0)
    for (let row = 0; row < 3; row++) {
      shape(g, 'box', concrete, [0, 0.4 + row * 0.8, -row * 1.3], [len, 0.8 + row * 0.1, 1.3], false)
      for (let i = 0; i < len / 1.1; i++) {
        if (rnd() < 0.3) continue
        shape(g, 'sphere', seats[Math.floor(rnd() * 4)], [i * 1.1 - len / 2 + 0.5, 1.15 + row * 0.82, -row * 1.3], [0.5, 0.65, 0.5], false)
      }
    }
  }
  side(46, 0, -FIELD.hh - 5, 0)
  side(28, -FIELD.hw - 6, 0, 90)
  side(28, FIELD.hw + 6, 0, -90)
}

export async function createScene(canvas) {
  const app = new pc.Application(canvas, { graphicsDeviceOptions: { antialias: true } })
  app.setCanvasFillMode(pc.FILLMODE_FILL_WINDOW)
  app.setCanvasResolution(pc.RESOLUTION_AUTO)
  window.addEventListener('resize', () => app.resizeCanvas())
  app.scene.ambientLight = new pc.Color(0.5, 0.52, 0.58)

  const camera = new pc.Entity('camera')
  camera.addComponent('camera', { clearColor: color('#a8dcff'), fov: 45, farClip: 400 })
  app.root.addChild(camera)
  const sun = new pc.Entity('sun')
  sun.addComponent('light', {
    type: 'directional', color: color('#fff4e0'), intensity: 1.2, castShadows: true,
    shadowDistance: 80, shadowResolution: 2048, shadowBias: 0.3, normalOffsetBias: 0.05,
  })
  sun.setEulerAngles(50, 30, 0)
  app.root.addChild(sun)

  shape(app.root, 'plane', material('#8fa37f'), [0, -0.05, 0], [200, 1, 200], false)
  shape(app.root, 'plane', material('#fff', { map: pitchTexture(app) }), [0, 0, 0], [(FIELD.hw + 3) * 2, 1, (FIELD.hh + 3) * 2], false)
  const board = material('#2b4c9b')
  for (const z of [-1, 1]) shape(app.root, 'box', board, [0, 0.15, z * (FIELD.hh + 0.3)], [FIELD.hw * 2 + 0.8, 0.3, 0.2])
  for (const x of [-1, 1]) shape(app.root, 'box', board, [x * (FIELD.hw + 0.3), 0.15, 0], [0.2, 0.3, FIELD.hh * 2 + 0.8])

  const ringMat = material('#ff3b30', { emissive: 1 })
  const ring = Array.from({ length: 96 }, () => shape(app.root, 'box', ringMat, [0, 0.06, 0], [1, 0.1, 0.18], false))
  let zoneR = -1
  const setZone = (r) => {
    if (r === zoneR) return
    zoneR = r
    ring.forEach((e, i) => {
      const t = (i / ring.length) * Math.PI * 2, x = Math.sin(t) * r, z = Math.cos(t) * r
      e.enabled = Math.abs(x) < FIELD.hw && Math.abs(z) < FIELD.hh
      e.setLocalPosition(x, 0.06, z)
      e.setLocalEulerAngles(0, (t * 180) / Math.PI, 0)
      e.setLocalScale((Math.PI * 2 * r) / ring.length * 0.7, 0.1, 0.18)
    })
  }

  app.start()
  const [goalModel, stadium] = await Promise.all([loadModel(app, 'goal'), loadModel(app, 'stadium')])
  goal(app, goalModel, -1); goal(app, goalModel, 1)
  if (stadium) {
    const { holder } = fitModel(stadium, 90, 'x')
    holder.setPosition(0, -0.12, 0)
    app.root.addChild(holder)
    trimStadium(holder)
  } else stands(app)

  const target = new pc.Vec3(), offset = new pc.Vec3(0, 30, 24)
  const follow = (x, z, near, dt) => {
    const k = Math.min(1, dt * 5)
    const aspect = canvas.clientWidth / canvas.clientHeight
    const wide = Math.max(1, 1.5 / aspect)
    const want = near ? [x * 0.85, z * 0.85, 17 * wide, 12.5 * wide] : [0, 2, 33 * wide, 25 * wide]
    target.lerp(target, new pc.Vec3(want[0], 0, want[1]), k)
    offset.lerp(offset, new pc.Vec3(0, want[2], want[3]), k)
    camera.setPosition(target.x + offset.x, target.y + offset.y, target.z + offset.z)
    camera.lookAt(target)
  }
  follow(0, 0, false, 1)

  const far = new pc.Vec3()
  /** 画面の点の真下にある地面の位置 */
  const groundPoint = (sx, sy) => {
    camera.camera.screenToWorld(sx, sy, 100, far)
    const from = camera.getPosition()
    const u = from.y / Math.max(0.001, from.y - far.y)
    return { x: from.x + (far.x - from.x) * u, z: from.z + (far.z - from.z) * u }
  }
  const projected = new pc.Vec3()
  const toScreen = (x, y, z) => camera.camera.worldToScreen(new pc.Vec3(x, y, z), projected)

  return { app, follow, groundPoint, toScreen, setZone }
}
