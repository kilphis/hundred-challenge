import { analyze } from './analyze'
import { arrange } from './arrange'
import { demoAnalysis } from './demo'
import { BEATS_PER_BAR } from './defs'
import { download, encodeMidi, renderWav } from './exporter'
import { Player } from './player'
import { decodeFile, listMics, Recorder } from './recorder'
import { currentId, loadAll, newId, removeProject, saveProject, type Project } from './storage'
import type { Analysis, Note } from './types'

const BLANK: Analysis = { notes: [], keyPc: 0, minor: false, bpm: 120, centsDev: 0, durationSec: 0, contour: [], env: [] }
const MAX_REC_SEC = 20
const clamp = (v: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, v))

class Store {
  id = $state(newId())
  name = $state('草原のテーマ')
  analysis = $state.raw<Analysis>(demoAnalysis())
  notes = $state<Note[]>(demoAnalysis().notes)
  scene = $state(0)
  style = $state(0)
  tempo = $state(118)
  bright = $state(60)
  intense = $state(70)
  seed = $state(1)
  muted = $state<Record<string, boolean>>({})
  accent = $state(localStorage.getItem('hamcraft.accent') ?? '#4DF0B0')

  phase = $state<'idle' | 'rec' | 'analyzing'>('idle')
  recBars = $state<number[]>([])
  recSec = $state(0)
  level = $state(0)
  error = $state('')
  sample = $state(true) // 見本の鼻歌を表示中
  mics = $state<{ id: string; label: string }[]>([])
  micId = $state('')

  playing = $state(false)
  beat = $state(0)
  loop = $state(true)
  volume = $state(0.8)
  preview = $state(false)
  exported = $state(false)
  busy = $state('')

  projects = $state<Project[]>([])
  savedAt = $state(0)

  song = $derived(
    arrange(this.notes, this.analysis.keyPc, this.analysis.minor, {
      scene: this.scene, style: this.style, tempo: 0, bright: this.bright, intense: this.intense, seed: this.seed,
    }),
  )

  private player = new Player()
  private rec = new Recorder()
  private raf = 0
  private history: string[] = []
  private resumeBeat = 0
  private autoStop = 0

  constructor() {
    this.player.onStop = () => {
      this.playing = false
      cancelAnimationFrame(this.raf)
      this.beat = this.preview ? this.resumeBeat : this.player.beat()
      this.preview = false
    }
    this.projects = loadAll()
    const cur = this.projects.find((p) => p.id === currentId())
    if (cur) this.open(cur.id)
  }

  /** コンポーネントの $effect から呼ぶ: 設定を音に反映・自動保存 */
  sync() {
    this.player.setLive({ style: this.style, bright: this.bright, tempo: this.tempo, muted: { ...this.muted } })
    this.player.setVolume(this.volume)
    localStorage.setItem('hamcraft.accent', this.accent)
  }
  private restartTimer = 0
  /** 曲の中身・テンポが変わったら、鳴らしている最中なら位置を保って鳴らし直す */
  resync() {
    const song = this.song
    void this.tempo
    clearTimeout(this.restartTimer)
    this.restartTimer = window.setTimeout(() => { if (this.playing) this.player.restart(song) }, 80)
  }
  private saveTimer = 0
  autosave() {
    const snap = this.snapshot()
    clearTimeout(this.saveTimer)
    this.saveTimer = window.setTimeout(() => {
      saveProject(snap)
      this.projects = loadAll()
      this.savedAt = Date.now()
    }, 500)
  }
  private snapshot(): Project {
    return {
      id: this.id, name: this.name, updated: Date.now(), analysis: $state.snapshot(this.analysis) as Analysis,
      notes: $state.snapshot(this.notes) as Note[],
      scene: this.scene, style: this.style, tempo: this.tempo, bright: this.bright, intense: this.intense, seed: this.seed,
    }
  }

  // ---------- 曲の出し入れ ----------
  open(id: string) {
    const p = loadAll().find((x) => x.id === id)
    if (!p) return
    this.player.rewind(0); this.beat = 0
    Object.assign(this, { id: p.id, name: p.name, scene: p.scene, style: p.style, tempo: p.tempo, bright: p.bright, intense: p.intense, seed: p.seed })
    this.analysis = p.analysis
    this.notes = p.notes
    this.sample = p.analysis.durationSec === 8 && p.analysis.bpm === 118 && p.analysis.contour.length === demoAnalysis().contour.length
    this.history = []; this.exported = false; this.error = ''
  }
  newSong() {
    this.player.rewind(0); this.beat = 0
    this.id = newId(); this.name = '新しい曲'
    this.analysis = BLANK; this.notes = []; this.sample = false
    this.seed = 1; this.history = []; this.exported = false; this.error = ''
  }
  remove(id: string) {
    removeProject(id)
    this.projects = loadAll()
    if (id === this.id) this.newSong()
  }
  loadDemo() { this.apply(demoAnalysis(), true) }

  // ---------- 録音・解析 ----------
  async refreshMics() {
    try { this.mics = await listMics() } catch { /* 許可前は空 */ }
  }
  async toggleRec() {
    if (this.phase === 'rec') return this.stopRec()
    if (this.phase !== 'idle') return
    this.player.stop()
    this.error = ''
    try {
      this.recBars = []
      await this.rec.start(this.micId || undefined, (rms, sec) => {
        this.level = clamp(rms * 6, 0, 1)
        this.recSec = sec
        this.recBars = [...this.recBars.slice(-71), clamp(rms * 7, 0.04, 1)]
      })
      this.phase = 'rec'
      this.autoStop = window.setTimeout(() => void this.stopRec(), MAX_REC_SEC * 1000)
      void this.refreshMics()
    } catch (e) {
      this.error = 'マイクを使えませんでした。ブラウザのマイク許可を確かめてください(' + (e instanceof Error ? e.message : e) + ')'
    }
  }
  async stopRec() {
    if (this.phase !== 'rec') return
    clearTimeout(this.autoStop)
    const sr = this.rec.sampleRate
    const samples = this.rec.stop()
    this.level = 0
    await this.analyzeSamples(samples, sr)
  }
  async loadFile(file: File) {
    this.player.stop(); this.error = ''
    try {
      const { samples, sr } = await decodeFile(file)
      await this.analyzeSamples(samples, sr)
    } catch { this.error = '音声ファイルを読めませんでした' }
  }
  private async analyzeSamples(samples: Float32Array, sr: number) {
    this.phase = 'analyzing'
    await new Promise((r) => setTimeout(r, 30)) // 「解析中」を一度描かせてから計算
    try {
      const a = analyze(samples, sr)
      if (!a.notes.length) this.error = '音が見つかりませんでした。もう少し大きめの声で、「ん〜」と一定の高さで歌ってみてください'
      else this.apply(a, false)
    } finally { this.phase = 'idle' }
  }
  private apply(a: Analysis, sample: boolean) {
    this.player.rewind(0); this.beat = 0
    this.analysis = a
    this.notes = a.notes.map((n) => ({ ...n }))
    this.tempo = clamp(Math.round(a.bpm), 70, 200)
    this.sample = sample
    this.history = []; this.exported = false; this.error = ''
  }

  // ---------- ノート編集 ----------
  private push() { this.history.push(JSON.stringify($state.snapshot(this.notes))); if (this.history.length > 50) this.history.shift() }
  undo() { const h = this.history.pop(); if (h) this.notes = JSON.parse(h) }
  get canUndo() { return this.history.length > 0 }
  /** 並べ直し: 同じ始まりは1つに、重なりは前の音を縮める */
  private tidy(keep?: number) {
    const s = [...this.notes].sort((a, b) => a.t - b.t || (a.id === keep ? 1 : -1))
    const out: Note[] = []
    for (const n of s) {
      const prev = out[out.length - 1]
      if (prev && prev.t === n.t) out.pop()
      out.push(n)
    }
    for (let i = 0; i < out.length - 1; i++) out[i].len = Math.max(0.25, Math.min(out[i].len, out[i + 1].t - out[i].t))
    this.notes = out
  }
  checkpoint() { this.push() }
  addNote(t: number, midi: number, len = 1): number {
    this.push()
    const id = Math.max(0, ...this.notes.map((n) => n.id)) + 1
    this.notes.push({ id, t, len: Math.min(len, 16 - t), midi })
    this.tidy(id)
    return id
  }
  editNote(id: number, p: Partial<Pick<Note, 't' | 'len' | 'midi'>>) {
    const n = this.notes.find((x) => x.id === id)
    if (!n) return
    Object.assign(n, p)
    this.tidy(id)
  }
  removeNote(id: number) { this.push(); this.notes = this.notes.filter((n) => n.id !== id) }

  // ---------- 再生 ----------
  private loopRange() { return { lo: 0, hi: this.song.beats } }
  private run() {
    this.playing = true
    const tick = () => { this.beat = this.player.beat(); if (this.playing) this.raf = requestAnimationFrame(tick) }
    tick()
  }
  togglePlay() {
    if (this.playing) return this.player.stop()
    this.sync()
    const { lo, hi } = this.loopRange()
    const from = this.beat >= hi - 0.01 ? lo : this.beat
    this.preview = false
    this.player.start(this.song, { from, lo, hi, loop: this.loop })
    this.run()
  }
  /** 鼻歌のメロディだけ(Aメロの4小節)を聴く */
  togglePreview() {
    if (this.playing) { const wasPreview = this.preview; this.player.stop(); if (wasPreview) return }
    this.sync()
    this.resumeBeat = this.beat
    this.preview = true
    const A = this.song.sections[1].start
    this.player.start(this.song, { from: A, lo: A, hi: A + 16, loop: false, only: 'm' })
    this.run()
  }
  seek(b: number) {
    this.beat = b
    if (this.playing && !this.preview) this.player.start(this.song, { from: b, lo: 0, hi: this.song.beats, loop: this.loop })
    else if (!this.playing) this.player.rewind(b)
  }
  setLoop(v: boolean) {
    this.loop = v
    if (this.playing && !this.preview) this.player.start(this.song, { from: this.player.beat(), lo: 0, hi: this.song.beats, loop: v })
  }
  audition(midi: number) { this.sync(); this.player.audition(midi) }
  toggleMute(id: string) { this.muted = { ...this.muted, [id]: !this.muted[id] } }
  regenerate() { this.seed++ }

  get seconds() { return (this.song.beats * 60) / this.tempo }
  get barOf() { return Math.floor(this.beat / BEATS_PER_BAR) }

  // ---------- 書き出し ----------
  private fileBase() { return (this.name.trim() || 'hamcraft').replace(/[\\/:*?"<>|]/g, '_') }
  async exportWav() {
    this.busy = 'WAV を作っています…'
    try {
      download(await renderWav(this.song, { tempo: this.tempo, style: this.style, bright: this.bright, muted: { ...this.muted } }), this.fileBase() + '.wav')
      this.exported = true
    } finally { this.busy = '' }
  }
  exportMidi() {
    download(encodeMidi(this.song, { tempo: this.tempo, style: this.style, muted: { ...this.muted }, title: this.name }), this.fileBase() + '.mid')
    this.exported = true
  }
}

export const app = new Store()
