import { BASS, BASS_DENSE, BEATS_PER_BAR, DRUMS, LAYOUT, PHRASE_BEATS, PROGRESSIONS, TOTAL_BARS } from './defs'
import { shiftInScale, snapToScale, triad } from './theory'
import type { ChordInfo, Note, Params, Section, Song, SongNote, Track } from './types'

function rng(seed: number) {
  let a = (seed * 2654435761) >>> 0
  return () => {
    a = (a + 0x6d2b79f5) >>> 0
    let t = a
    t = Math.imul(t ^ (t >>> 15), t | 1)
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61)
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

/** 鼻歌のフレーズを 4小節ぶんに整える(短ければ繰り返して埋める) */
export function fitPhrase(notes: Note[]): { t: number; dur: number; midi: number }[] {
  if (!notes.length) return []
  const end = Math.max(...notes.map((n) => n.t + n.len))
  const bars = Math.min(4, Math.max(1, Math.ceil(end / BEATS_PER_BAR - 1e-6)))
  const span = bars <= 1 ? 4 : bars <= 2 ? 8 : PHRASE_BEATS
  const out: { t: number; dur: number; midi: number }[] = []
  for (let off = 0; off < PHRASE_BEATS; off += span) {
    for (const n of notes) {
      if (n.t >= span || off + n.t >= PHRASE_BEATS) continue
      out.push({ t: off + n.t, dur: Math.min(n.len, PHRASE_BEATS - off - n.t), midi: n.midi })
    }
  }
  return out.sort((a, b) => a.t - b.t)
}

const norm = (m: number, lo: number) => { while (m < lo) m += 12; while (m >= lo + 12) m -= 12; return m }

export function arrange(melody: Note[], keyPc: number, minor: boolean, p: Params): Song {
  const r = rng(p.seed)
  const T = p.intense / 100
  const phrase = fitPhrase(melody)

  // ---- 構成 ----
  const sections: Section[] = []
  let bar = 0
  for (const s of LAYOUT) { sections.push({ ...s, start: bar * BEATS_PER_BAR }); bar += s.bars }
  const [intro, A, B, C, outro] = sections.map((s) => s.start)

  // ---- コード: Aメロの音にいちばん合う回し方を選ぶ ----
  const prog = PROGRESSIONS[p.scene]
  const chordOf = (deg: number): ChordInfo => triad(keyPc, minor, deg, 48)
  let rot = 0, bestScore = -1
  for (let k = 0; k < 4; k++) {
    let sc = 0
    for (const n of phrase) {
      const c = chordOf(prog[(Math.floor(n.t / BEATS_PER_BAR) + k) % 4])
      if (c.tones.some((t) => (t - n.midi) % 12 === 0)) sc += n.dur
    }
    if (sc > bestScore) { bestScore = sc; rot = k }
  }
  const degs: number[] = []
  for (let i = 0; i < TOTAL_BARS; i++) {
    const s = sections.findIndex((x) => i * BEATS_PER_BAR >= x.start && i * BEATS_PER_BAR < x.start + x.bars * BEATS_PER_BAR)
    const local = i - sections[s].start / BEATS_PER_BAR
    if (s === 0) degs.push(prog[(rot + local) % 4])
    else if (s === 1) degs.push(prog[(rot + local) % 4])
    else if (s === 2) degs.push(prog[(rot + 2 + local) % 4])
    else if (s === 3) degs.push(prog[(rot + 1 + local) % 4])
    else degs.push(local === 0 ? 4 : 0) // 終わりは V → I
  }
  const chords = degs.map(chordOf)

  // ---- メロディ ----
  const mel: SongNote[] = []
  const put = (off: number, vel: number, f: (n: { t: number; dur: number; midi: number }, i: number) => number | null) =>
    phrase.forEach((n, i) => {
      const m = f(n, i)
      if (m !== null) mel.push({ t: off + n.t, dur: n.dur * 0.95, midi: m, vel })
    })
  put(A, 0.9, (n) => n.midi)
  put(B, 0.85, (n, i) => (n.t >= 8 ? shiftInScale(n.midi, keyPc, minor, 2) : r() < 0.3 ? shiftInScale(n.midi, keyPc, minor, i % 2 ? 1 : -1) : n.midi))
  put(C, 1, (n) => n.midi)
  put(C, 0.5, (n) => n.midi + 12)
  const head = phrase.filter((n) => n.t < 4)
  head.forEach((n) => mel.push({ t: outro + n.t, dur: n.dur * 0.95, midi: n.midi, vel: 0.75 }))
  if (phrase.length) {
    const last = phrase[phrase.length - 1].midi
    let tonic = keyPc + 12 * Math.round((last - keyPc) / 12)
    tonic = snapToScale(tonic, keyPc, minor)
    mel.push({ t: outro + 4, dur: 4, midi: tonic, vel: 0.7 })
  }

  // ---- ベース ----
  const bass: SongNote[] = []
  for (let b = 0; b < TOTAL_BARS; b++) {
    const t0 = b * BEATS_PER_BAR
    if (t0 < A) continue
    const inChorus = t0 >= C && t0 < outro
    const pat = t0 >= outro ? BASS[4] : inChorus || T > 0.75 ? (p.scene >= 3 ? BASS[p.scene] : BASS_DENSE) : BASS[p.scene]
    const root = norm(chords[b].tones[0], p.scene === 3 ? 28 : 36)
    for (const [o, d, k] of pat) {
      if (T < 0.25 && o % 1 !== 0 && p.scene !== 1) continue
      bass.push({ t: t0 + o, dur: d * 0.9, midi: k === 0 ? root : k === 1 ? root + 7 : root + 12, vel: 0.8 * (0.8 + 0.2 * T) })
    }
  }

  // ---- ドラム ----
  const dr: SongNote[] = []
  const D = DRUMS[p.scene]
  const hit = (t: number, midi: number, vel: number) => dr.push({ t, dur: 0.2, midi, vel: Math.min(1, vel) })
  for (let b = 0; b < TOTAL_BARS; b++) {
    const t0 = b * BEATS_PER_BAR
    const sec = sections.findIndex((x) => t0 >= x.start && t0 < x.start + x.bars * BEATS_PER_BAR)
    const lastBar = t0 + BEATS_PER_BAR >= sections[sec].start + sections[sec].bars * BEATS_PER_BAR
    const step = (s: number) => t0 + s * 0.25
    if (sec === 0) { if (b === 1) D.hat.filter((s) => s % 4 === 0).forEach((s) => hit(step(s), 42, 0.35)); continue }
    if (sec === 4) { if (b === TOTAL_BARS - 1) { hit(t0, 36, 0.9); hit(t0, 45, 0.7) } else { D.kick.forEach((s) => hit(step(s), 36, 0.8)); D.snare.forEach((s) => hit(step(s), 38, 0.5)) } continue }
    D.kick.forEach((s) => hit(step(s), 36, 0.9))
    D.snare.forEach((s) => hit(step(s), 38, 0.85))
    D.tom.forEach((s) => hit(step(s), 45, 0.7))
    const dense = sec === 3 && T > 0.5 || D.hatDense && T > 0.35
    const hats = T < 0.25 ? D.hat.filter((s) => s % 4 === 0) : dense ? Array.from({ length: 16 }, (_, i) => i) : D.hat
    hats.forEach((s) => hit(step(s), 42, (s % 4 === 0 ? 0.65 : 0.4) * (0.6 + 0.4 * T)))
    if (sec === 3 && T > 0.6 && !D.kick.includes(14)) hit(step(14), 36, 0.7)
    if (lastBar && T > 0.2) {
      const pick = r()
      const fill = pick < 0.5 ? [12, 13, 14, 15] : [12, 14, 15]
      fill.forEach((s, i) => hit(step(s), p.scene === 3 || pick > 0.8 ? 45 : 38, 0.55 + i * 0.12))
    }
  }

  // ---- アルペジオ ----
  const arp: SongNote[] = []
  const lift = p.bright > 66 ? 12 : p.bright < 33 ? -12 : 0
  const shapes = [[0, 1, 2, 1], [0, 2, 1, 2], [0, 1, 2, 3]]
  let shape = shapes[Math.floor(r() * shapes.length)]
  for (let b = 0; b < TOTAL_BARS; b++) {
    const t0 = b * BEATS_PER_BAR
    if (t0 >= outro + BEATS_PER_BAR) continue
    if (t0 === A || t0 === B || t0 === C) shape = shapes[Math.floor(r() * shapes.length)]
    const [r0, r3, r5] = chords[b].tones
    const base = norm(r0, 60) + lift
    const tones = [base, r3 - r0 + base, r5 - r0 + base, base + 12]
    const fine = T > 0.6 && t0 >= B && p.scene !== 3
    const per = p.scene === 3 || p.scene === 4 && T < 0.5 ? 1 : fine ? 0.25 : 0.5
    const n = BEATS_PER_BAR / per
    for (let i = 0; i < n; i++) {
      arp.push({ t: t0 + i * per, dur: per * 0.85, midi: tones[shape[i % shape.length]], vel: (t0 >= C ? 0.55 : 0.45) * (0.8 + 0.2 * T) })
    }
  }

  // ---- パッド ----
  const pad: SongNote[] = []
  for (let b = 0; b < TOTAL_BARS; b++) {
    const [r0, r3, r5] = chords[b].tones
    const base = norm(r0, 48) + (p.bright < 33 ? -12 : 0)
    const tones = [base, r3 - r0 + base, r5 - r0 + base]
    if (p.bright > 70) tones.push(base + 12)
    for (const m of tones) pad.push({ t: b * BEATS_PER_BAR, dur: BEATS_PER_BAR * 0.98, midi: m, vel: 0.32 })
  }

  const mk = (id: Track['id'], notes: SongNote[]): Track => ({ id, notes: notes.sort((a, b) => a.t - b.t) })
  return {
    beats: TOTAL_BARS * BEATS_PER_BAR,
    sections,
    chords,
    tracks: [mk('m', mel), mk('b', bass), mk('d', dr), mk('a', arp), mk('p', pad)],
  }
}
