// 時間はすべて「拍」(4/4、1拍=四分音符)。1/4拍(16分音符)に量子化する。
export interface Note { id: number; t: number; len: number; midi: number }

export type TrackId = 'm' | 'b' | 'd' | 'a' | 'p'
/** 曲の中の1音。ドラムのトラックでは midi が GM のドラム番号(36 キック・38 スネア・42 ハット・45 タム) */
export interface SongNote { t: number; dur: number; midi: number; vel: number }
export interface Track { id: TrackId; notes: SongNote[] }
export interface Section { name: string; detail: string; bars: number; start: number }
export interface ChordInfo { name: string; tones: number[] } // tones は midi(根音・3度・5度)

export interface Params { scene: number; style: number; tempo: number; bright: number; intense: number; seed: number }

export interface Song {
  beats: number
  sections: Section[]
  chords: ChordInfo[] // 1小節に1つ、全16
  tracks: Track[]
}

export interface Analysis {
  notes: Note[]
  keyPc: number
  minor: boolean
  bpm: number
  centsDev: number
  durationSec: number
  contour: { t: number; midi: number }[] // t は拍
  env: number[] // 0..1 を 72 本
}
