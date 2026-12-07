// コインを手に入れたときの演出: 画面の上からコインが降ってきて、床(画面の下端)で跳ねて消える。
// 等級ごとに量と色を変える。調整する数値は RAIN と TIERS に集めてある。
// 使い方: window.coinRain("rare") (HomeLive の .Gacha フックが結果を出すときに呼ぶ)

const RAIN = {
  radius: [14, 22],     // コインの半径(px)の範囲
  spawnSpan: 1.1,       // 何秒かけて降らせ始めるか
  gravity: 1800,        // 重力(px/秒²)
  bounce: 0.45,         // 床で跳ね返る強さ(1 = 落ちた高さまで戻る)
  friction: 0.8,        // 床で跳ねるたびの横の減速
  spin: [6, 14],        // 回る速さ(ラジアン/秒)の範囲
  life: 1.4,            // 床に着いてから消え始めるまでの秒
  fade: 0.5,            // 消えるのにかける秒
}

// count: 枚数 / hue: 色相(null なら1枚ずつ虹の色) / sat, light: 彩度と明るさ(%)
const TIERS = {
  normal: {count: 14, hue: 35, sat: 70, light: 50},   // 銅
  rare:   {count: 36, hue: 48, sat: 95, light: 55},   // 金
  super:  {count: 90, hue: null, sat: 90, light: 60}, // 虹
}

const rand = ([a, b]) => a + Math.random() * (b - a)

function makeCoin(tier, w) {
  const r = rand(RAIN.radius)
  return {
    x: Math.random() * w,
    y: -r * 2 - Math.random() * 120,
    vx: (Math.random() - 0.5) * 160,
    vy: Math.random() * 200,
    r,
    angle: Math.random() * Math.PI * 2,
    spin: rand(RAIN.spin) * (Math.random() < 0.5 ? -1 : 1),
    hue: tier.hue ?? Math.random() * 360,
    delay: Math.random() * RAIN.spawnSpan,
    landedAt: null,
  }
}

// コイン1枚: 回転は横幅を cos で縮めて表す。縁・内側の輪・ハイライト
function drawCoin(ctx, c, tier, alpha) {
  const sx = Math.max(0.08, Math.abs(Math.cos(c.angle)))
  const front = Math.cos(c.angle) >= 0
  const {sat, light} = tier
  ctx.save()
  ctx.globalAlpha = alpha
  ctx.translate(c.x, c.y)
  ctx.scale(sx, 1)
  // 縁(暗い色)
  ctx.beginPath()
  ctx.arc(0, 0, c.r, 0, Math.PI * 2)
  ctx.fillStyle = `hsl(${c.hue} ${sat}% ${light - 22}%)`
  ctx.fill()
  // 面(左上が明るいグラデ)
  const g = ctx.createRadialGradient(-c.r * 0.35, -c.r * 0.35, c.r * 0.1, 0, 0, c.r)
  g.addColorStop(0, `hsl(${c.hue} ${sat}% ${Math.min(95, light + 30)}%)`)
  g.addColorStop(1, `hsl(${c.hue} ${sat}% ${front ? light : light - 10}%)`)
  ctx.beginPath()
  ctx.arc(0, 0, c.r * 0.86, 0, Math.PI * 2)
  ctx.fillStyle = g
  ctx.fill()
  // 内側の輪
  ctx.beginPath()
  ctx.arc(0, 0, c.r * 0.62, 0, Math.PI * 2)
  ctx.strokeStyle = `hsl(${c.hue} ${sat}% ${light - 15}% / .6)`
  ctx.lineWidth = Math.max(1.5, c.r * 0.08)
  ctx.stroke()
  ctx.restore()
}

let running = null

export function coinRain(tierId) {
  const tier = TIERS[tierId] ?? TIERS.normal
  running?.stop()

  const canvas = document.createElement("canvas")
  canvas.style.cssText = "position:fixed;inset:0;width:100vw;height:100vh;pointer-events:none;z-index:60"
  document.body.append(canvas)
  const ctx = canvas.getContext("2d")
  const dpr = window.devicePixelRatio || 1
  const resize = () => {
    canvas.width = innerWidth * dpr
    canvas.height = innerHeight * dpr
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0)
  }
  resize()
  addEventListener("resize", resize)

  const coins = Array.from({length: tier.count}, () => makeCoin(tier, innerWidth))
  let t = 0, last = performance.now(), raf = 0

  const stop = () => {
    cancelAnimationFrame(raf)
    removeEventListener("resize", resize)
    canvas.remove()
    running = null
  }

  const frame = (now) => {
    const dt = Math.min(0.05, (now - last) / 1000)
    last = now
    t += dt
    ctx.clearRect(0, 0, innerWidth, innerHeight)
    const floor = innerHeight
    let alive = 0
    for (const c of coins) {
      if (t < c.delay) { alive++; continue }
      c.vy += RAIN.gravity * dt
      c.x += c.vx * dt
      c.y += c.vy * dt
      c.angle += c.spin * dt
      if (c.y + c.r > floor) {
        c.y = floor - c.r
        c.vy = -c.vy * RAIN.bounce
        c.vx *= RAIN.friction
        c.spin *= RAIN.friction
        c.landedAt ??= t
      }
      let alpha = 1
      if (c.landedAt != null) {
        const k = (t - c.landedAt - RAIN.life) / RAIN.fade
        if (k >= 1) continue
        if (k > 0) alpha = 1 - k
      }
      alive++
      drawCoin(ctx, c, tier, alpha)
    }
    if (alive === 0) stop()
    else raf = requestAnimationFrame(frame)
  }
  raf = requestAnimationFrame(frame)
  running = {stop}
}

window.coinRain = coinRain
