import type { ChordInfo } from './types'

const SHARP = ['C', 'C♯', 'D', 'D♯', 'E', 'F', 'F♯', 'G', 'G♯', 'A', 'A♯', 'B']
export const MAJOR = [0, 2, 4, 5, 7, 9, 11]
export const MINOR = [0, 2, 3, 5, 7, 8, 10]

export const pcName = (pc: number) => SHARP[((pc % 12) + 12) % 12]
export const noteName = (midi: number) => pcName(midi) + (Math.floor(midi / 12) - 1)
export const isBlack = (midi: number) => [1, 3, 6, 8, 10].includes(((midi % 12) + 12) % 12)
export const scaleOf = (minor: boolean) => (minor ? MINOR : MAJOR)
export const keyLabel = (pc: number, minor: boolean) => `${pcName(pc)} ${minor ? 'マイナー' : 'メジャー'}`
export const midiToHz = (m: number) => 440 * Math.pow(2, (m - 69) / 12)

// Krumhansl-Kessler のキープロファイル
const KK_MAJ = [6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88]
const KK_MIN = [6.33, 2.68, 3.52, 5.38, 2.6, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17]

function corr(a: number[], b: number[]) {
  const n = a.length
  const ma = a.reduce((s, v) => s + v, 0) / n
  const mb = b.reduce((s, v) => s + v, 0) / n
  let num = 0, da = 0, db = 0
  for (let i = 0; i < n; i++) {
    num += (a[i] - ma) * (b[i] - mb)
    da += (a[i] - ma) ** 2
    db += (b[i] - mb) ** 2
  }
  return da && db ? num / Math.sqrt(da * db) : 0
}

/** 音高クラスごとの重み(長さ)から、いちばん合う長調・短調を選ぶ */
export function detectKey(weights: number[]): { pc: number; minor: boolean } {
  let best = { pc: 0, minor: false, s: -2 }
  for (let pc = 0; pc < 12; pc++) {
    const rot = (p: number[]) => p.map((_, i) => p[(i - pc + 12) % 12])
    const sMaj = corr(weights, rot(KK_MAJ))
    const sMin = corr(weights, rot(KK_MIN))
    if (sMaj > best.s) best = { pc, minor: false, s: sMaj }
    if (sMin > best.s) best = { pc, minor: true, s: sMin }
  }
  return { pc: best.pc, minor: best.minor }
}

/** いちばん近い音階の音に寄せる(同じ近さなら下へ) */
export function snapToScale(midi: number, keyPc: number, minor: boolean): number {
  const sc = scaleOf(minor)
  for (let d = 0; d < 7; d++) {
    for (const m of [midi - d, midi + d]) {
      if (sc.includes((((m - keyPc) % 12) + 12) % 12)) return m
    }
  }
  return midi
}

/** 音階の上で degrees 段だけずらす(音階外の音は先に寄せる) */
export function shiftInScale(midi: number, keyPc: number, minor: boolean, degrees: number): number {
  const sc = scaleOf(minor)
  const m = snapToScale(midi, keyPc, minor)
  const rel = m - keyPc
  const oct = Math.floor(rel / 12)
  let idx = sc.indexOf(((rel % 12) + 12) % 12) + degrees
  let o = oct
  while (idx < 0) { idx += 7; o-- }
  while (idx > 6) { idx -= 7; o++ }
  return keyPc + o * 12 + sc[idx]
}

/** 音階の度数(0=主音)から三和音を作る。根音は baseMidi 以上の最も近い音 */
export function triad(keyPc: number, minor: boolean, degree: number, baseMidi: number): ChordInfo {
  const sc = scaleOf(minor)
  const at = (d: number) => sc[d % 7] + 12 * Math.floor(d / 7)
  let root = keyPc + at(degree)
  while (root < baseMidi) root += 12
  while (root >= baseMidi + 12) root -= 12
  const third = root + (at(degree + 2) - at(degree))
  const fifth = root + (at(degree + 4) - at(degree))
  const q3 = third - root, q5 = fifth - root
  const suffix = q5 === 6 ? 'dim' : q3 === 3 ? 'm' : ''
  return { name: pcName(root) + suffix, tones: [root, third, fifth] }
}
