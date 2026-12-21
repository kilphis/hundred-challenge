// 調整で変わるものはここに集める(シーン・音色・進行・パターン・色)
import type { TrackId } from './types'

export const SCENES = ['フィールド', 'ボス戦', '街・村', 'ダンジョン', 'タイトル'] as const
export const STYLES = ['8bit チップ', '16bit シンセ', 'オーケストラ', 'ローファイ'] as const

export const TRACKS: { id: TrackId; name: string; color: string }[] = [
  { id: 'm', name: 'メロディ', color: '#4DF0B0' },
  { id: 'b', name: 'ベース', color: '#7AA8FF' },
  { id: 'd', name: 'ドラム', color: '#FFC857' },
  { id: 'a', name: 'アルペジオ', color: '#FF7AA8' },
  { id: 'p', name: 'パッド', color: '#B79CFF' },
]

/** スタイルごとの音色。voice は voices.ts の名前、program は MIDI 書き出し用(GM) */
export const INSTRUMENTS: { label: string; voice: string; program: number }[][] = [
  [ // 8bit
    { label: 'パルス波 25%', voice: 'pulse25', program: 80 },
    { label: '三角波', voice: 'tri', program: 38 },
    { label: 'ノイズ + キック', voice: 'drums8', program: 0 },
    { label: '矩形波 12.5%', voice: 'pulse125', program: 80 },
    { label: 'サイン波', voice: 'sine', program: 89 },
  ],
  [ // 16bit
    { label: 'FMリード', voice: 'fm', program: 81 },
    { label: 'シンセベース', voice: 'synbass', program: 39 },
    { label: 'ドラムマシン', voice: 'drumsm', program: 0 },
    { label: 'アルペジエーター', voice: 'arpsaw', program: 82 },
    { label: 'ストリングパッド', voice: 'strpad', program: 50 },
  ],
  [ // オーケストラ
    { label: 'フルート', voice: 'flute', program: 73 },
    { label: 'コントラバス', voice: 'contrabass', program: 43 },
    { label: 'ティンパニ', voice: 'timp', program: 47 },
    { label: 'ハープ', voice: 'harp', program: 46 },
    { label: '弦楽アンサンブル', voice: 'strpad2', program: 48 },
  ],
  [ // ローファイ
    { label: 'エレピ', voice: 'epiano', program: 4 },
    { label: 'ウッドベース', voice: 'woodbass', program: 32 },
    { label: 'ブラシドラム', voice: 'brush', program: 0 },
    { label: 'ギター', voice: 'guitar', program: 25 },
    { label: 'テープパッド', voice: 'tapepad', program: 89 },
  ],
]

/** シーンごとのコード進行(音階の度数。0=主音)。4小節で一巡 */
export const PROGRESSIONS: number[][] = [
  [0, 5, 3, 4], // フィールド I–vi–IV–V
  [0, 6, 5, 4], // ボス戦 i–VII–VI–V
  [0, 3, 0, 4], // 街・村 I–IV–I–V
  [0, 5, 2, 6], // ダンジョン
  [0, 2, 3, 4], // タイトル
]

/** ベース: [小節内の拍位置, 長さ(拍), 0=根音 1=5度 2=オクターブ上] */
type BassStep = [number, number, number]
export const BASS: BassStep[][] = [
  [[0, 1.5, 0], [2, 1, 0], [3, 1, 1]],
  [[0, .5, 0], [.5, .5, 0], [1, .5, 2], [1.5, .5, 0], [2, .5, 0], [2.5, .5, 0], [3, .5, 2], [3.5, .5, 1]],
  [[0, 1, 0], [2, 1, 1]],
  [[0, 3, 0], [3, 1, 1]],
  [[0, 4, 0]],
]
export const BASS_DENSE = BASS[1]

/** ドラム: 16分(16マス/小節)のマス番号。kick 36 / snare 38 / hat 42 / tom 45 */
export interface DrumPat { kick: number[]; snare: number[]; hat: number[]; tom: number[]; hatDense: boolean }
export const DRUMS: DrumPat[] = [
  { kick: [0, 8], snare: [4, 12], hat: [0, 2, 4, 6, 8, 10, 12, 14], tom: [], hatDense: false },
  { kick: [0, 6, 8, 10], snare: [4, 12], hat: [0, 2, 4, 6, 8, 10, 12, 14], tom: [], hatDense: true },
  { kick: [0, 8], snare: [12], hat: [0, 4, 8, 12], tom: [], hatDense: false },
  { kick: [0, 10], snare: [], hat: [], tom: [6, 14], hatDense: false },
  { kick: [0], snare: [8], hat: [0, 4, 8, 12], tom: [], hatDense: false },
]

export const LAYOUT = [ // 曲の構成(小節数)。全16小節
  { name: 'イントロ', bars: 2, detail: '2小節' },
  { name: 'Aメロ', bars: 4, detail: '4小節(鼻歌そのまま)' },
  { name: 'Bメロ', bars: 4, detail: '4小節(変奏)' },
  { name: 'サビ', bars: 4, detail: '4小節(盛り上げ)' },
  { name: 'アウトロ', bars: 2, detail: '2小節' },
] as const
export const TOTAL_BARS = 16
export const PHRASE_BEATS = 16
export const BEATS_PER_BAR = 4

export const ACCENTS = ['#4DF0B0', '#7AA8FF', '#FFC857', '#FF7AA8']
