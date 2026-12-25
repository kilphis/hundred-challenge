// 読み込んだモデルの手直し: T字の腕を下ろす / 服を選手の色に塗り替える(骨の無いモデル向け)
import { pc, canvasTexture } from './scene.js'

const ARM_DOWN = 68 * (Math.PI / 180)  // 腕を下ろす角度
// 服が描かれているテクスチャ上の範囲(左上が0)。player モデル専用で、肌の部分は含めない
const KIT_AREAS = [[0, 0, 1, 0.5], [0.5, 0.5, 0.5, 0.25]]

const smooth = (a, b, v) => { const u = Math.min(1, Math.max(0, (v - a) / (b - a))); return u * u * (3 - 2 * u) }

/** 頂点を肩のまわりに回して腕を下ろす。横幅が身長に近い(=腕を広げている)ときだけ */
export function lowerArms(asset) {
  for (const render of asset.resource.renders) {
    for (const mesh of render.resource.meshes) {
      const pos = [], nor = [], uv = [], index = []
      mesh.getPositions(pos); mesh.getNormals(nor); mesh.getUvs(0, uv); mesh.getIndices(index)
      const { center, halfExtents } = mesh.aabb
      const height = halfExtents.y * 2, foot = center.y - halfExtents.y
      if (halfExtents.x * 2 < height * 0.8) continue
      const px = height * 0.1, py = foot + height * 0.76
      for (let i = 0; i < pos.length; i += 3) {
        const x = pos[i] - center.x, side = Math.sign(x)
        const w = smooth(px * 0.7, px * 1.6, Math.abs(x)) * smooth(foot + height * 0.55, foot + height * 0.65, pos[i + 1])
        if (!w) continue
        const t = -side * ARM_DOWN * w, c = Math.cos(t), s = Math.sin(t)
        const dx = x - side * px, dy = pos[i + 1] - py
        pos[i] = center.x + side * px + dx * c - dy * s
        pos[i + 1] = py + dx * s + dy * c
        const nx = nor[i], ny = nor[i + 1]
        nor[i] = nx * c - ny * s; nor[i + 1] = nx * s + ny * c
      }
      mesh.setPositions(pos); mesh.setNormals(nor); mesh.setUvs(0, uv); mesh.setIndices(index)
      mesh.update()
    }
  }
}

const painted = new Map()

/** 赤い服の画素だけを hex の色に置き換えたテクスチャを作る */
function kitTexture(app, source, hex) {
  const key = `${hex}`
  if (painted.has(key)) return painted.get(key)
  const target = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16))
  const texture = canvasTexture(app, source.width, source.height, (g, w, h) => {
    g.drawImage(source, 0, 0)
    for (const [x, y, aw, ah] of KIT_AREAS) {
      const img = g.getImageData(x * w, y * h, aw * w, ah * h), d = img.data
      for (let i = 0; i < d.length; i += 4) {
        const [r, gr, b] = [d[i], d[i + 1], d[i + 2]]
        if (r < 40 || gr > r * 0.45 || b > r * 0.55) continue // 赤でない画素は残す
        const shade = Math.min(1.2, r / 125)
        d[i] = target[0] * shade; d[i + 1] = target[1] * shade; d[i + 2] = target[2] * shade
      }
      g.putImageData(img, x * w, y * h)
    }
  })
  painted.set(key, texture)
  return texture
}

/** instantiate した1体の服を塗り替える(材質は他の選手と分ける) */
export function paintKit(app, entity, hex) {
  for (const render of entity.findComponents('render')) {
    for (const mi of render.meshInstances) {
      const source = mi.material.diffuseMap?.getSource?.()
      if (!(mi.material instanceof pc.StandardMaterial) || !source?.width) continue
      const material = mi.material.clone()
      material.diffuseMap = kitTexture(app, source, hex)
      material.update()
      mi.material = material
    }
  }
}

/** 観客席のモデル: 影を切り、手前側(カメラの前をふさぐ面)と内蔵のゴールを消す */
export function trimStadium(entity, frontZ = 18) {
  const v = new pc.Vec3()
  for (const render of entity.findComponents('render')) {
    render.castShadows = false
    for (const mi of render.meshInstances) {
      if (mi.material.name === 'Goal_Post') { mi.visible = false; continue }
      if (mi.material.name.startsWith('Seats')) { mi.material.diffuse.set(0.32, 0.5, 0.9); mi.material.update() }
      const world = mi.node.getWorldTransform(), pos = [], index = [], keep = []
      mi.mesh.getPositions(pos); mi.mesh.getIndices(index)
      const front = new Uint8Array(pos.length / 3)
      for (let i = 0; i < front.length; i++) {
        world.transformPoint(v.set(pos[i * 3], pos[i * 3 + 1], pos[i * 3 + 2]), v)
        front[i] = v.z > frontZ ? 1 : 0
      }
      for (let i = 0; i < index.length; i += 3) {
        if (front[index[i]] || front[index[i + 1]] || front[index[i + 2]]) continue
        keep.push(index[i], index[i + 1], index[i + 2])
      }
      mi.mesh.setIndices(keep)
      mi.mesh.update(pc.PRIMITIVE_TRIANGLES, false)
    }
  }
}
