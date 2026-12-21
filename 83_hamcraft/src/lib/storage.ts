import type { Analysis, Note } from './types'

export interface Project {
  id: string; name: string; updated: number
  analysis: Analysis; notes: Note[]
  scene: number; style: number; tempo: number; bright: number; intense: number; seed: number
}
const KEY = 'hamcraft.projects.v1'
const CUR = 'hamcraft.current.v1'

export function loadAll(): Project[] {
  try { return JSON.parse(localStorage.getItem(KEY) ?? '[]') } catch { return [] }
}
export function saveProject(p: Project) {
  const all = loadAll().filter((x) => x.id !== p.id)
  all.unshift(p)
  localStorage.setItem(KEY, JSON.stringify(all.slice(0, 30)))
  localStorage.setItem(CUR, p.id)
}
export function removeProject(id: string) {
  localStorage.setItem(KEY, JSON.stringify(loadAll().filter((x) => x.id !== id)))
}
export const currentId = () => localStorage.getItem(CUR)
export const newId = () => Math.random().toString(36).slice(2, 10)
