import type { Analysis, Note } from './types'

// 録音がまだ無いときの見本(Cメジャー)。row は D5 から下へ数えた段
const ROW_MIDI = [74, 72, 71, 69, 67, 65, 64, 62, 60, 59, 57, 55, 53, 52]
const SRC: [number, number, number][] = [[0,1,6],[1,1,4],[2,2,1],[4,1,2],[5,1,4],[6,2,6],[8,1,5],[9,1,3],[10,1,1],[11,1,0],[12,3,1]]

export function demoAnalysis(): Analysis {
  const notes: Note[] = SRC.map(([t, len, r], i) => ({ id: i + 1, t, len, midi: ROW_MIDI[r] }))
  const contour: { t: number; midi: number }[] = []
  for (const n of notes) for (let k = 0; k <= 8; k++) {
    contour.push({ t: n.t + (n.len * k) / 8, midi: n.midi + Math.sin(k * 1.7 + n.t) * 0.22 })
  }
  const env: number[] = []
  for (let i = 0; i < 72; i++) {
    const beat = (i / 72) * 16
    const on = notes.some((n) => beat >= n.t && beat < n.t + n.len)
    env.push(on ? 0.45 + 0.5 * Math.abs(Math.sin(i * 0.5)) : 0.06)
  }
  return { notes, keyPc: 0, minor: false, bpm: 118, centsDev: 18, durationSec: 8, contour, env }
}
