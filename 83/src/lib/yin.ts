/** YIN 法(de Cheveigné & Kawahara 2002)。1フレームの基本周波数と確からしさを返す。 */
export function yin(buf: Float32Array, sr: number, fmin = 80, fmax = 1000, thr = 0.15): { f0: number; clarity: number } {
  const tauMax = Math.min(Math.floor(sr / fmin), (buf.length >> 1) - 1)
  const tauMin = Math.max(2, Math.floor(sr / fmax))
  const W = buf.length - tauMax - 1
  if (W <= 0) return { f0: 0, clarity: 0 }

  // 差分関数 d(τ) と、累積平均正規化 d'(τ)
  const d = new Float32Array(tauMax + 1)
  for (let tau = 1; tau <= tauMax; tau++) {
    let s = 0
    for (let j = 0; j < W; j++) {
      const x = buf[j] - buf[j + tau]
      s += x * x
    }
    d[tau] = s
  }
  const cm = new Float32Array(tauMax + 1)
  cm[0] = 1
  let run = 0
  for (let tau = 1; tau <= tauMax; tau++) {
    run += d[tau]
    cm[tau] = run > 0 ? (d[tau] * tau) / run : 1
  }

  // 最初に しきい値を下回った谷の底を採る。無ければ全体の最小
  let tau = -1
  for (let t = tauMin; t < tauMax; t++) {
    if (cm[t] < thr) {
      while (t + 1 < tauMax && cm[t + 1] < cm[t]) t++
      tau = t
      break
    }
  }
  if (tau < 0) {
    let best = tauMin
    for (let t = tauMin; t <= tauMax; t++) if (cm[t] < cm[best]) best = t
    if (cm[best] > 0.35) return { f0: 0, clarity: 1 - cm[best] }
    tau = best
  }

  // 放物線補間で谷の底をサンプル間にそろえる
  let t0 = tau
  if (tau > 1 && tau < tauMax) {
    const a = cm[tau - 1], b = cm[tau], c = cm[tau + 1]
    const den = a + c - 2 * b
    if (den !== 0) t0 = tau + (a - c) / (2 * den)
  }
  return { f0: sr / t0, clarity: 1 - cm[tau] }
}
