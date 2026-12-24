// キーボードとマウス → サーバーに送る入力の形にする
import { BALL } from './shared/defs.js'

export function createControls(canvas, onPause) {
  const keys = new Set()
  const mouse = { x: innerWidth / 2, y: innerHeight / 2 }
  let downAt = null, k = 0, d = 0, tr = 0, power = 0

  const typing = (e) => e.target.closest?.('input, textarea, select')
  addEventListener('keydown', (e) => {
    if (e.key === 'Escape') return onPause()
    if (typing(e)) return
    if (e.code === 'Space' || e.code.startsWith('Arrow')) e.preventDefault()
    if (e.code === 'Space' && !e.repeat) d++
    keys.add(e.code)
  })
  addEventListener('keyup', (e) => keys.delete(e.code))
  addEventListener('blur', () => { keys.clear(); downAt = null })
  addEventListener('pointermove', (e) => { mouse.x = e.clientX; mouse.y = e.clientY })
  canvas.addEventListener('pointerdown', (e) => {
    mouse.x = e.clientX; mouse.y = e.clientY
    if (e.button === 0) downAt = performance.now()
    if (e.button === 2) tr++
  })
  // 右ボタンを押したまま左を離すと pointerup が来ないので mouseup で受ける
  addEventListener('mouseup', (e) => {
    if (e.button !== 0 || downAt === null) return
    power = charge(); k++; downAt = null
  })
  canvas.addEventListener('contextmenu', (e) => e.preventDefault())

  const charge = () => (downAt === null ? 0 : Math.min(1, (performance.now() - downAt) / 1000 / BALL.chargeTime))
  const axis = (neg, pos) => (pos.some((c) => keys.has(c)) ? 1 : 0) - (neg.some((c) => keys.has(c)) ? 1 : 0)

  return {
    mouse, charge,
    read(aim) {
      return {
        mx: axis(['KeyA', 'ArrowLeft'], ['KeyD', 'ArrowRight']),
        mz: axis(['KeyW', 'ArrowUp'], ['KeyS', 'ArrowDown']),
        a: aim, h: downAt !== null, p: power, k, d, tr,
      }
    },
  }
}
